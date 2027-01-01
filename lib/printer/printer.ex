defmodule JS2E.Printer do
  @moduledoc """
  Prints an intermediate representation of a JSON schema structure into a series
  of elm decoders.
  """

  require Elixir.EEx
  alias JS2E.Printer
  alias JsonSchema.Types

  alias Printer.{
    AllOfPrinter,
    AnyOfPrinter,
    ArrayPrinter,
    Context,
    EnumPrinter,
    ErrorUtil,
    ObjectPrinter,
    OneOfPrinter,
    PreamblePrinter,
    PrimitivePrinter,
    PrinterResult,
    SchemaResult,
    TuplePrinter,
    TypeReferencePrinter,
    UnionPrinter,
    Utils
  }

  alias Types.{
    AllOfType,
    AnyOfType,
    ArrayType,
    EnumType,
    ObjectType,
    OneOfType,
    PrimitiveType,
    TupleType,
    TypeReference,
    UnionType
  }

  alias Utils.Naming

  @output_location Application.compile_env(:js2e, :output_location)
  @templates_location Application.compile_env(:js2e, :templates_location)

  @package_location Path.join(
                      @templates_location,
                      "project/package.json.eex"
                    )
  EEx.function_from_file(
    :defp,
    :package_template,
    @package_location
  )

  @elm_json_location Path.join(
                       @templates_location,
                       "project/elm.json.eex"
                     )
  EEx.function_from_file(
    :defp,
    :elm_json_template,
    @elm_json_location
  )

  @mise_toml_location Path.join(
                        @templates_location,
                        "project/mise.toml.eex"
                      )
  EEx.function_from_file(
    :defp,
    :mise_toml_template,
    @mise_toml_location
  )

  @encode_location Path.join(
                     @templates_location,
                     "utils/encode.elm.eex"
                   )
  EEx.function_from_file(
    :defp,
    :encode_template,
    @encode_location,
    []
  )

  @spec print_schemas(Types.schemaDictionary(), String.t()) :: SchemaResult.t()
  def print_schemas(schema_dict, module_name) do
    init_file_dict = %{
      "./#{@output_location}/src/Helper/Encode.elm" => encode_template(),
      "./#{@output_location}/package.json" => package_template(),
      "./#{@output_location}/elm.json" => elm_json_template(),
      "./#{@output_location}/mise.toml" => mise_toml_template()
    }

    schema_dict
    |> Enum.reduce(SchemaResult.new(init_file_dict), fn {_id, schema_def}, acc ->
      context = Context.new(schema_def, schema_dict, module_name)
      file_path = create_file_path(schema_def.title, module_name)
      result = print_schema(context)

      errors =
        if result.errors != [] do
          [{schema_def.file_path, result.errors}]
        else
          []
        end

      %{file_path => result.printed_schema}
      |> SchemaResult.new(errors)
      |> SchemaResult.merge(acc)
    end)
  end

  @spec print_schema(Context.t()) :: PrinterResult.t()
  def print_schema(context) do
    type_dict = context.schema_def.types

    values =
      type_dict
      |> filter_aliases
      |> Enum.sort(&(&1.name < &2.name))

    preamble_result = PreamblePrinter.print_preamble(context)

    types_result =
      merge_results(
        values,
        context,
        &print_type/2
      )

    decoders_result =
      merge_results(
        values,
        context,
        &print_decoder/2
      )

    encoders_result =
      merge_results(
        values,
        context,
        &print_encoder/2
      )

    printer_result =
      preamble_result
      |> PrinterResult.merge(types_result)
      |> PrinterResult.merge(decoders_result)
      |> PrinterResult.merge(encoders_result)

    %{printer_result | printed_schema: printer_result.printed_schema <> "\n"}
  end

  @spec print_schemas_tests(Types.schemaDictionary(), String.t()) ::
          SchemaResult.t()
  def print_schemas_tests(schema_dict, module_name \\ "") do
    schema_dict
    |> Enum.reduce(SchemaResult.new(%{}), fn {_id, schema_def}, acc ->
      context = Context.new(schema_def, schema_dict, module_name)
      file_path = create_file_path(schema_def.title, module_name, true)
      result = print_schema_tests(context)

      errors =
        if result.errors != [] do
          [{schema_def.file_path, result.errors}]
        else
          []
        end

      %{file_path => result.printed_schema}
      |> SchemaResult.new(errors)
      |> SchemaResult.merge(acc)
    end)
  end

  @spec print_schema_tests(Context.t()) :: PrinterResult.t()
  def print_schema_tests(context) do
    type_dict = context.schema_def.types

    values =
      type_dict
      |> filter_aliases
      |> Enum.sort(&(&1.name < &2.name))

    tests_preamble_result =
      PreamblePrinter.print_tests_preamble(context)

    fuzzers_result =
      merge_results(
        values,
        context,
        &print_fuzzer/2
      )

    tests_printer_result =
      tests_preamble_result
      |> PrinterResult.merge(fuzzers_result)

    tests_printer_result
    |> Map.put(:printed_schema, tests_printer_result.printed_schema <> "\n")
  end

  @spec filter_aliases(Types.typeDictionary()) :: [Types.typeDefinition()]
  defp filter_aliases(type_dict) do
    type_dict
    |> Enum.reduce([], fn {path, value}, values ->
      if String.starts_with?(path, "#") do
        [value | values]
      else
        values
      end
    end)
  end

  @type process_fun :: (Types.typeDefinition(), Context.t() -> PrinterResult.t())

  @spec merge_results(
          [Types.typeDefinition()],
          Context.t(),
          process_fun
        ) :: PrinterResult.t()
  defp merge_results(values, context, process_fun) do
    values
    |> Enum.map(&process_fun.(&1, context))
    |> Enum.reduce(PrinterResult.new(), fn type_result, acc ->
      PrinterResult.merge(acc, type_result)
    end)
  end

  @spec print_type(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_type(type_def, context) do
    type_printers = [
      {AllOfType, &AllOfPrinter.print_type/2},
      {AnyOfType, &AnyOfPrinter.print_type/2},
      {ArrayType, &ArrayPrinter.print_type/2},
      {EnumType, &EnumPrinter.print_type/2},
      {ObjectType, &ObjectPrinter.print_type/2},
      {OneOfType, &OneOfPrinter.print_type/2},
      {PrimitiveType, &PrimitivePrinter.print_type/2},
      {TupleType, &TuplePrinter.print_type/2},
      {TypeReference, &TypeReferencePrinter.print_type/2},
      {UnionType, &UnionPrinter.print_type/2}
    ]

    type_printer =
      type_printers
      |> Enum.find(fn {type, _printer} -> type == type_def.__struct__ end)

    if type_printer != nil do
      {_type, printer} = type_printer
      printer.(type_def, context)
    else
      struct_name = get_struct_name(type_def)
      PrinterResult.new("", [ErrorUtil.unknown_type(struct_name)])
    end
  end

  @spec print_decoder(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_decoder(type_def, context) do
    decoder_printers = [
      {AllOfType, &AllOfPrinter.print_decoder/2},
      {AnyOfType, &AnyOfPrinter.print_decoder/2},
      {ArrayType, &ArrayPrinter.print_decoder/2},
      {EnumType, &EnumPrinter.print_decoder/2},
      {ObjectType, &ObjectPrinter.print_decoder/2},
      {OneOfType, &OneOfPrinter.print_decoder/2},
      {PrimitiveType, &PrimitivePrinter.print_decoder/2},
      {TupleType, &TuplePrinter.print_decoder/2},
      {TypeReference, &TypeReferencePrinter.print_decoder/2},
      {UnionType, &UnionPrinter.print_decoder/2}
    ]

    decoder_printer =
      decoder_printers
      |> Enum.find(fn {type, _printer} -> type == type_def.__struct__ end)

    if decoder_printer != nil do
      {_type, printer} = decoder_printer
      printer.(type_def, context)
    else
      struct_name = get_struct_name(type_def)
      PrinterResult.new("", [ErrorUtil.unknown_type(struct_name)])
    end
  end

  @spec print_encoder(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_encoder(type_def, context) do
    encoder_printers = [
      {AllOfType, &AllOfPrinter.print_encoder/2},
      {AnyOfType, &AnyOfPrinter.print_encoder/2},
      {ArrayType, &ArrayPrinter.print_encoder/2},
      {EnumType, &EnumPrinter.print_encoder/2},
      {ObjectType, &ObjectPrinter.print_encoder/2},
      {OneOfType, &OneOfPrinter.print_encoder/2},
      {PrimitiveType, &PrimitivePrinter.print_encoder/2},
      {TupleType, &TuplePrinter.print_encoder/2},
      {TypeReference, &TypeReferencePrinter.print_encoder/2},
      {UnionType, &UnionPrinter.print_encoder/2}
    ]

    encoder_printer =
      encoder_printers
      |> Enum.find(fn {type, _printer} -> type == type_def.__struct__ end)

    if encoder_printer != nil do
      {_type, printer} = encoder_printer
      printer.(type_def, context)
    else
      struct_name = get_struct_name(type_def)
      PrinterResult.new("", [ErrorUtil.unknown_type(struct_name)])
    end
  end

  @spec print_fuzzer(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_fuzzer(type_def, context) do
    fuzzer_printers = [
      {AllOfType, &AllOfPrinter.print_fuzzer/2},
      {AnyOfType, &AnyOfPrinter.print_fuzzer/2},
      {ArrayType, &ArrayPrinter.print_fuzzer/2},
      {EnumType, &EnumPrinter.print_fuzzer/2},
      {ObjectType, &ObjectPrinter.print_fuzzer/2},
      {OneOfType, &OneOfPrinter.print_fuzzer/2},
      {PrimitiveType, &PrimitivePrinter.print_fuzzer/2},
      {TupleType, &TuplePrinter.print_fuzzer/2},
      {TypeReference, &TypeReferencePrinter.print_fuzzer/2},
      {UnionType, &UnionPrinter.print_fuzzer/2}
    ]

    fuzzer_printer =
      fuzzer_printers
      |> Enum.find(fn {type, _printer} -> type == type_def.__struct__ end)

    if fuzzer_printer != nil do
      {_type, printer} = fuzzer_printer
      printer.(type_def, context)
    else
      struct_name = get_struct_name(type_def)
      PrinterResult.new("", [ErrorUtil.unknown_type(struct_name)])
    end
  end

  @spec create_file_path(String.t(), String.t()) :: String.t()
  defp create_file_path(title, module_name, is_test \\ false) do
    file_name = Naming.normalize_identifier(title, :upcase)

    cond do
      is_test == true and module_name != "" ->
        "./#{@output_location}/tests/#{module_name}/#{file_name}Tests.elm"

      is_test == true and module_name == nil ->
        "./#{@output_location}/tests/#{file_name}Tests.elm"

      module_name != "" ->
        "./#{@output_location}/src/#{module_name}/#{file_name}.elm"

      true ->
        "./#{@output_location}/src/#{file_name}.elm"
    end
  end

  @spec get_struct_name(struct) :: String.t()
  defp get_struct_name(struct) do
    struct.__struct__
    |> to_string
    |> String.split(".")
    |> List.last()
  end
end

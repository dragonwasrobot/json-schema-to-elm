defmodule JS2E do
  @moduledoc ~S"""
  Transforms one or more JSON schema files into their corresponding
  Elm types and JSON decoders.

  Expects a PATH to one or more JSON schema files from which to generate
  Elm code.

      js2e PATH [--module-name NAME]

  The JSON schema(s) at the given PATH will be converted to Elm types
  and JSON decoders.

  ## Options

      * `--module-name` - the module name prefix for the printed Elm modules \
      default value is 'Data'.
  """

  require Logger
  alias JS2E.Printer
  alias JsonSchema.Parser.{ParserError, ParserWarning}
  alias JsonSchema.Types
  alias Printer.{PrinterError, SchemaResult}

  @output_location Application.compile_env(:js2e, :output_location)

  @spec main([String.t()]) :: :ok
  def main(args) do
    {options, paths, errors} = OptionParser.parse(args, switches: [module_name: :string])

    if Enum.empty?(paths) == true do
      IO.puts(@moduledoc)
      exit(:normal)
    end

    if errors != [] do
      print_error("Error: Found one or more errors in the supplied options")
      exit({:unknown_arguments, errors})
    end

    files = resolve_all_paths(paths)

    if Enum.empty?(files) == true do
      print_error("Error: Could not find any JSON files in path: #{inspect(paths)}")

      exit(:no_files)
    end

    output_path = create_output_dir(options)
    generate(files, output_path)
  end

  @spec resolve_all_paths([String.t()]) :: [Path.t()]
  defp resolve_all_paths(paths) do
    paths
    |> Enum.filter(&File.exists?/1)
    |> Enum.reduce([], fn filename, files ->
      cond do
        File.dir?(filename) ->
          walk_directory(filename) ++ files

        String.ends_with?(filename, ".json") ->
          [filename | files]

        true ->
          files
      end
    end)
  end

  @spec walk_directory(String.t()) :: [String.t()]
  defp walk_directory(dir) do
    dir
    |> File.ls!()
    |> Enum.reduce([], fn file, files ->
      filename = "#{dir}/#{file}"

      cond do
        File.dir?(filename) ->
          walk_directory(filename) ++ files

        String.ends_with?(file, ".json") ->
          [filename | files]

        true ->
          files
      end
    end)
  end

  @spec create_output_dir(list) :: String.t()
  defp create_output_dir(options) do
    module_name =
      if Keyword.has_key?(options, :module_name) do
        Keyword.get(options, :module_name)
      else
        "Data"
      end

    "#{@output_location}/src"
    |> Path.join(module_name)
    |> String.replace(".", "/")
    |> File.mkdir_p!()

    "#{@output_location}/src/Helper"
    |> File.mkdir_p!()

    "#{@output_location}/tests"
    |> Path.join(module_name)
    |> String.replace(".", "/")
    |> File.mkdir_p!()

    module_name
  end

  @spec generate([String.t()], String.t()) :: :ok
  def generate(schema_paths, module_name) do
    Logger.info("Parsing JSON schema files!")

    case parse_json_schemas(schema_paths) do
      {:ok, schema_dict} -> print_elm_files(schema_dict, module_name)
      :error -> :ok
    end
  end

  @spec parse_json_schemas([Path.t()]) :: {:ok, Types.schemaDictionary()} | :error
  defp parse_json_schemas(schema_paths) do
    parser_result = JsonSchema.parse_schema_files(schema_paths)

    parser_result.warnings
    |> Enum.each(fn {file_path, warnings} ->
      pretty_parser_warnings(file_path, warnings)
    end)

    if parser_result.errors != [] do
      parser_result.errors
      |> Enum.each(fn {file_path, errors} ->
        pretty_parser_errors(file_path, errors)
      end)

      :error
    else
      {:ok, parser_result.schema_dict}
    end
  end

  @spec print_elm_files(Types.schemaDictionary(), String.t()) :: :ok
  defp print_elm_files(schema_dict, module_name) do
    Logger.info("Converting to Elm code!")

    printer_result = Printer.print_schemas(schema_dict, module_name)
    tests_printer_result = Printer.print_schemas_tests(schema_dict, module_name)

    cond do
      printer_result.errors != [] ->
        printer_result.errors
        |> Enum.each(fn {file_path, errors} ->
          pretty_printer_errors(file_path, errors)
        end)

      tests_printer_result.errors != [] ->
        tests_printer_result.errors
        |> Enum.each(fn {file_path, errors} ->
          pretty_printer_errors(file_path, errors)
        end)

      true ->
        Logger.info("Printing Elm code to file(s)!")

        file_dict = printer_result.file_dict
        tests_file_dict = tests_printer_result.file_dict

        write_files_to_disk(file_dict, module_name)
        write_files_to_disk(tests_file_dict, module_name)

        IO.puts(render_output_message(@output_location))
    end
  end

  @spec write_files_to_disk(SchemaResult.fileDictionary(), String.t()) :: :ok
  defp write_files_to_disk(file_dict, file_folder) do
    file_dict
    |> Enum.each(fn {file_path, file_content} ->
      normalized_file_path = normalize_file_path(file_path, file_folder)
      Logger.debug("Writing file '#{normalized_file_path}'")

      {:ok, file} = File.open(normalized_file_path, [:write])
      IO.binwrite(file, file_content)
      File.close(file)

      Logger.info("Created file '#{normalized_file_path}'")
    end)
  end

  @spec normalize_file_path(String.t(), String.t()) :: String.t()
  defp normalize_file_path(file_path, module_name) do
    String.replace(
      file_path,
      module_name,
      String.replace(module_name, ".", "/")
    )
  end

  @spec render_output_message(String.t()) :: String.t()
  defp render_output_message(output_location) do
    """
    Elm types, decoders, encoders and tests
    written to '#{output_location}'.

    Go to '#{output_location}' and run

        $ npm install

    followed by

        $ npm test

    in order to run 'elm-test' test suite
    on the generated Elm source code.
    """
  end

  @spec pretty_parser_warnings(Path.t(), [ParserWarning.t()]) :: :ok
  defp pretty_parser_warnings(file_path, warnings) do
    if warnings != [] do
      warning_header()

      warnings
      |> Enum.group_by(fn warning -> warning.warning_type end)
      |> Enum.each(fn {warning_type, warnings} ->
        warnings
        |> Enum.map(fn w -> w.message end)
        |> pretty_print(warning_type, file_path)
      end)
    end

    :ok
  end

  @spec pretty_parser_errors(Path.t(), [ParserError.t()]) :: :ok
  defp pretty_parser_errors(file_path, errors) do
    if errors != [] do
      errors
      |> Enum.group_by(fn err -> err.error_type end)
      |> Enum.each(fn {error_type, errors} ->
        errors
        |> Enum.map(fn e -> e.message end)
        |> pretty_print(error_type, file_path)
      end)
    end

    :ok
  end

  @spec pretty_printer_errors(Path.t(), PrinterError.t()) :: :ok
  defp pretty_printer_errors(file_path, errors) do
    if errors != [] do
      errors
      |> Enum.group_by(fn err -> err.error_type end)
      |> Enum.each(fn {error_type, errors} ->
        errors
        |> Enum.map(fn e -> e.message end)
        |> pretty_print(error_type, file_path)
      end)
    end

    :ok
  end

  @spec pretty_print([String.t()], String.t(), Path.t()) :: :ok
  defp pretty_print(messages, header, file_path) do
    pretty_header = format_header(header)
    padding = generate_padding(pretty_header, file_path)

    messages
    |> Enum.each(fn message ->
      print_header("--- #{pretty_header} #{padding} #{file_path}\n")
      IO.puts(message)
    end)

    :ok
  end

  @spec format_header(String.t()) :: String.t()
  defp format_header(header) do
    header
    |> to_string
    |> String.replace("_", " ")
    |> String.upcase()
  end

  @spec generate_padding(String.t(), Path.t()) :: String.t()
  defp generate_padding(header, file_path) do
    String.duplicate(
      "-",
      max(
        0,
        74 - String.length(header) -
          String.length(file_path)
      )
    )
  end

  defp print_error(str) do
    IO.puts(IO.ANSI.format([:cyan, str]))
  end

  defp print_header(str) do
    IO.puts(IO.ANSI.format([:cyan, str]))
  end

  defp warning_header do
    header = String.duplicate("^", 35) <> " WARNINGS " <> String.duplicate("^", 35)

    IO.puts(IO.ANSI.format([:yellow, header]))
  end
end

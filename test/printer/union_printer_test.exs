defmodule JS2ETest.Printer.UnionPrinter do
  use ExUnit.Case

  alias JS2E.Printer
  alias JsonSchema.Types
  alias Printer.{Context, UnionPrinter}
  alias Types.{SchemaDefinition, UnionType}

  # TESTS

  test "print union type value" do
    result = UnionPrinter.print_type(union_type(), context())

    expected_union_type_program = """
    type FavoriteNumber
        = FavoriteNumber_F Float
        | FavoriteNumber_I Int
    """

    union_type_program = result.printed_schema

    assert union_type_program == expected_union_type_program
  end

  test "print union type with null value" do
    result = UnionPrinter.print_type(union_type_with_null(), context())

    expected_union_type_program = """
    type FavoriteNumber
        = FavoriteNumber_F Float
        | FavoriteNumber_I Int
    """

    union_type_program = result.printed_schema

    assert union_type_program == expected_union_type_program
  end

  test "print union decoder" do
    result = UnionPrinter.print_decoder(union_type(), context())

    expected_union_decoder_program = """
    favoriteNumberDecoder : Decoder FavoriteNumber
    favoriteNumberDecoder =
        Decode.oneOf [ Decode.float |> Decode.map FavoriteNumber_F
                     , Decode.int |> Decode.map FavoriteNumber_I
                     ]
    """

    union_decoder_program = result.printed_schema

    assert union_decoder_program == expected_union_decoder_program
  end

  test "print union decoder with null value" do
    result = UnionPrinter.print_decoder(union_type_with_null(), context())

    expected_union_decoder_program = """
    favoriteNumberDecoder : Decoder (Maybe FavoriteNumber)
    favoriteNumberDecoder =
        Decode.oneOf [ Decode.float |> Decode.map (FavoriteNumber_F >> Just)
                     , Decode.int |> Decode.map (FavoriteNumber_I >> Just)
                     , Decode.null Nothing
                     ]
    """

    union_decoder_program = result.printed_schema

    assert union_decoder_program == expected_union_decoder_program
  end

  test "print union encoder" do
    result = UnionPrinter.print_encoder(union_type(), context())

    expected_union_encoder_program = """
    encodeFavoriteNumber : FavoriteNumber -> Value
    encodeFavoriteNumber favoriteNumber =
        case favoriteNumber of
            FavoriteNumber_F floatValue ->
                Encode.float floatValue

            FavoriteNumber_I intValue ->
                Encode.int intValue
    """

    union_encoder_program = result.printed_schema

    assert union_encoder_program == expected_union_encoder_program
  end

  test "print union fuzzer" do
    result = UnionPrinter.print_fuzzer(union_type(), context())

    expected_union_fuzzer = """
    favoriteNumberFuzzer : Fuzzer FavoriteNumber
    favoriteNumberFuzzer =
        Fuzz.oneOf
            [ Fuzz.map FavoriteNumber_F Fuzz.niceFloat
            , Fuzz.map FavoriteNumber_I Fuzz.int
            ]


    encodeDecodeFavoriteNumberTest : Test
    encodeDecodeFavoriteNumberTest =
        fuzz favoriteNumberFuzzer "can encode and decode FavoriteNumber" <|
            \\favoriteNumber ->
                favoriteNumber
                    |> encodeFavoriteNumber
                    |> Decode.decodeValue favoriteNumberDecoder
                    |> Expect.equal (Ok favoriteNumber)
    """

    union_fuzzer = result.printed_schema

    assert union_fuzzer == expected_union_fuzzer
  end

  # FIXTURES

  defp union_type,
    do: %UnionType{
      name: "favoriteNumber",
      path: ["#", "definitions", "favoriteNumber"],
      types: [:number, :integer]
    }

  defp union_type_with_null,
    do: %UnionType{
      name: "favoriteNumber",
      path: ["#", "definitions", "favoriteNumber"],
      types: [:number, :integer, :null]
    }

  defp context do
    schema_def = %SchemaDefinition{
      description: "Test schema",
      id: URI.parse("http://example.com/test.json"),
      file_path: "test.json",
      title: "Test",
      types: %{}
    }

    Context.new(schema_def, %{}, "Domain")
  end
end

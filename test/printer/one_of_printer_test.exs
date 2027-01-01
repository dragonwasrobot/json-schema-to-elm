defmodule JS2ETest.Printer.OneOfPrinter do
  use ExUnit.Case

  alias JS2E.Printer
  alias JsonSchema.Types
  alias Printer.{Context, OneOfPrinter}
  alias Types.{ObjectType, OneOfType, SchemaDefinition, TypeReference}

  test "print 'one of' type value" do
    result = OneOfPrinter.print_type(one_of_type(), context())

    expected_one_of_type_program = """
    type Shape
        = ShapeSq Square
        | ShapeCi Circle
    """

    one_of_type_program = result.printed_schema

    assert one_of_type_program == expected_one_of_type_program
  end

  test "print 'one of' decoder" do
    result = OneOfPrinter.print_decoder(one_of_type(), context())

    expected_one_of_decoder_program = """
    shapeDecoder : Decoder Shape
    shapeDecoder =
        Decode.oneOf [ squareDecoder |> Decode.map ShapeSq
                     , circleDecoder |> Decode.map ShapeCi
                     ]
    """

    one_of_decoder_program = result.printed_schema

    assert one_of_decoder_program == expected_one_of_decoder_program
  end

  test "print 'one of' encoder" do
    result = OneOfPrinter.print_encoder(one_of_type(), context())

    expected_one_of_encoder_program = """
    encodeShape : Shape -> Value
    encodeShape shape =
        case shape of
            ShapeSq square ->
                encodeSquare square

            ShapeCi circle ->
                encodeCircle circle
    """

    one_of_encoder_program = result.printed_schema

    assert one_of_encoder_program == expected_one_of_encoder_program
  end

  test "print 'one of' fuzzer" do
    result = OneOfPrinter.print_fuzzer(one_of_type(), context())

    expected_one_of_fuzzer_program = """
    shapeFuzzer : Fuzzer Shape
    shapeFuzzer =
        Fuzz.oneOf
            [ squareFuzzer
            , circleFuzzer
            ]


    encodeDecodeShapeTest : Test
    encodeDecodeShapeTest =
        fuzz shapeFuzzer "can encode and decode Shape" <|
            \\shape ->
                shape
                    |> encodeShape
                    |> Decode.decodeValue shapeDecoder
                    |> Expect.equal (Ok shape)
    """

    one_of_fuzzer_program = result.printed_schema

    assert one_of_fuzzer_program == expected_one_of_fuzzer_program
  end

  # FIXTURES

  defp one_of_type,
    do: %OneOfType{
      name: "shape",
      path: URI.parse("#/definitions/shape"),
      types: [
        URI.parse("#/shape/oneOf/0"),
        URI.parse("#/shape/oneOf/1")
      ]
    }

  defp type_dict,
    do: %{
      "#/shape/oneOf/0" => %TypeReference{
        name: "square",
        path: URI.parse("#/definitions/square")
      },
      "#/shape/oneOf/1" => %TypeReference{
        name: "circle",
        path: URI.parse("#/definitions/circle")
      },
      "#/definitions/square" => %ObjectType{
        name: "square",
        path: URI.parse("#"),
        required: ["color", "size"],
        properties: %{
          "color" => URI.parse("#/properties/color"),
          "title" => URI.parse("#/properties/size")
        },
        pattern_properties: %{}
      },
      "#/definitions/circle" => %ObjectType{
        name: "circle",
        path: URI.parse("#"),
        required: ["color", "radius"],
        properties: %{
          "color" => URI.parse("#/properties/color"),
          "radius" => URI.parse("#/properties/radius")
        },
        pattern_properties: %{}
      }
    }

  defp context do
    schema_def = %SchemaDefinition{
      description: "Test schema",
      id: URI.parse("http://example.com/test.json"),
      file_path: "test.json",
      title: "Test",
      types: type_dict()
    }

    Context.new(schema_def, %{}, "Domain")
  end
end

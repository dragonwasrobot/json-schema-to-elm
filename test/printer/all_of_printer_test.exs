defmodule JS2ETest.Printer.AllOfPrinter do
  use ExUnit.Case

  alias JS2E.Printer.{AllOfPrinter, Context}

  alias JsonSchema.Types.{
    AllOfType,
    EnumType,
    ObjectType,
    PrimitiveType,
    SchemaDefinition,
    TypeReference
  }

  # TESTS

  test "print 'all of' type value" do
    result = AllOfPrinter.print_type(all_of_type(), context())

    all_of_type_program = result.printed_schema

    expected_all_of_type_program = """
    type alias FancyCircle =
        { circle : Circle
        , color : Color
        , description : Maybe String
        }
    """

    assert all_of_type_program == expected_all_of_type_program
  end

  test "print 'all of' decoder" do
    result = AllOfPrinter.print_decoder(all_of_type(), context())

    expected_all_of_decoder_program = """
    fancyCircleDecoder : Decoder FancyCircle
    fancyCircleDecoder =
        Decode.succeed FancyCircle
            |> custom circleDecoder
            |> required "color" colorDecoder
            |> optional "description" Decode.string
    """

    all_of_decoder_program = result.printed_schema

    assert all_of_decoder_program == expected_all_of_decoder_program
  end

  test "print 'all of' encoder" do
    result = AllOfPrinter.print_encoder(all_of_type(), context())

    expected_all_of_encoder_program = """
    encodeFancyCircle : FancyCircle -> Value
    encodeFancyCircle fancyCircle =
        []
            |> Encode.required "color" fancyCircle.color encodeColor
            |> Encode.optional "description" fancyCircle.description Encode.string
            |> Encode.required "radius" fancyCircle.circle.radius Encode.float
            |> Encode.object
    """

    all_of_encoder_program = result.printed_schema

    assert all_of_encoder_program == expected_all_of_encoder_program
  end

  test "print 'all of' fuzzer" do
    result = AllOfPrinter.print_fuzzer(all_of_type(), context())

    expected_all_of_fuzzer_program = """
    fancyCircleFuzzer : Fuzzer FancyCircle
    fancyCircleFuzzer =
        Fuzz.map3
            FancyCircle
            circleFuzzer
            colorFuzzer
            Fuzz.string


    encodeDecodeFancyCircleTest : Test
    encodeDecodeFancyCircleTest =
        fuzz fancyCircleFuzzer "can encode and decode FancyCircle object" <|
            \\fancyCircle ->
                fancyCircle
                    |> encodeFancyCircle
                    |> Decode.decodeValue fancyCircleDecoder
                    |> Expect.equal (Ok fancyCircle)
    """

    all_of_fuzzer_program = result.printed_schema

    assert all_of_fuzzer_program == expected_all_of_fuzzer_program
  end

  # FIXTURES

  defp path, do: "#/definitions/fancyCircle"

  def all_of_type do
    %AllOfType{
      name: "fancyCircle",
      path: URI.parse(path()),
      types: [
        URI.parse(Path.join(path(), "allOf/0")),
        URI.parse(Path.join(path(), "allOf/1"))
      ]
    }
  end

  def type_dict do
    %{
      "#/definitions/fancyCircle/allOf/0" => %ObjectType{
        name: :anonymous,
        path: URI.parse(Path.join(path(), "allOf/0")),
        required: ["color"],
        properties: %{
          "color" => URI.parse(Path.join(path(), "allOf/0/properties/color")),
          "description" => URI.parse(Path.join(path(), "allOf/0/properties/description"))
        },
        pattern_properties: %{}
      },
      "#/definitions/fancyCircle/allOf/0/properties/color" => %TypeReference{
        name: "color",
        path: URI.parse("#/definitions/color")
      },
      "#/definitions/color" => %EnumType{
        name: "color",
        path: URI.parse("#/definitions/color"),
        type: "string",
        values: ["red", "yellow", "green"]
      },
      "#/definitions/fancyCircle/allOf/0/properties/description" => %PrimitiveType{
        name: "description",
        path: URI.parse(Path.join(path(), "allOf/0/properties/description")),
        type: :string
      },
      "#/definitions/fancyCircle/allOf/1" => %TypeReference{
        name: :anonymous,
        path: URI.parse("#/definitions/circle")
      },
      "#/definitions/circle" => %ObjectType{
        name: "circle",
        path: URI.parse("#/definitions/circle"),
        required: ["radius"],
        properties: %{
          "radius" => URI.parse("#/definitions/circle/properties/radius")
        },
        pattern_properties: %{}
      },
      "#/definitions/circle/properties/radius" => %PrimitiveType{
        name: "radius",
        path: URI.parse("#/definitions/circle/properties/radius"),
        type: :number
      }
    }
  end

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

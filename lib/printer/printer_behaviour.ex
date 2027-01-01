defmodule JS2E.Printer.PrinterBehaviour do
  @moduledoc """
  Describes the functions needed to implement a printer of a JSON schema node.
  """

  alias JS2E.Printer.{Context, PrinterResult}
  alias JsonSchema.Types

  @callback print_type(
              Types.typeDefinition(),
              Context.t()
            ) :: PrinterResult.t()

  @callback print_decoder(
              Types.typeDefinition(),
              Context.t()
            ) :: PrinterResult.t()

  @callback print_encoder(
              Types.typeDefinition(),
              Context.t()
            ) :: PrinterResult.t()

  @callback print_fuzzer(
              Types.typeDefinition(),
              Context.t()
            ) :: PrinterResult.t()
end

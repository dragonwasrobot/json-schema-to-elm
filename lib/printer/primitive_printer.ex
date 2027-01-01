defmodule JS2E.Printer.PrimitivePrinter do
  @behaviour JS2E.Printer.PrinterBehaviour
  @moduledoc """
  A printer for printing an 'object' type decoder.
  """

  alias JS2E.Printer.{Context, PrinterResult}
  alias JsonSchema.Types

  @impl JS2E.Printer.PrinterBehaviour
  @spec print_type(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_type(_primitive_type, _context) do
    PrinterResult.new("")
  end

  @impl JS2E.Printer.PrinterBehaviour
  @spec print_decoder(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_decoder(_primitive_type, _context) do
    PrinterResult.new("")
  end

  @impl JS2E.Printer.PrinterBehaviour
  @spec print_encoder(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_encoder(_primitive_type, _context) do
    PrinterResult.new("")
  end

  @impl JS2E.Printer.PrinterBehaviour
  @spec print_fuzzer(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_fuzzer(_primitive_type, _context) do
    PrinterResult.new("")
  end
end

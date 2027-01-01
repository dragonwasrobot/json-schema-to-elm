defmodule JS2E.Printer.TypeReferencePrinter do
  @behaviour JS2E.Printer.PrinterBehaviour
  @moduledoc """
  A printer for printing a type reference decoder.
  """

  alias JS2E.Printer
  alias JsonSchema.Types
  alias Printer.{Context, PrinterResult}
  alias Types.TypeReference

  @impl JS2E.Printer.PrinterBehaviour
  @spec print_type(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_type(%TypeReference{name: _name, path: _path}, _context) do
    PrinterResult.new("")
  end

  @impl JS2E.Printer.PrinterBehaviour
  @spec print_decoder(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_decoder(%TypeReference{name: _name, path: _path}, _context) do
    PrinterResult.new("")
  end

  @impl JS2E.Printer.PrinterBehaviour
  @spec print_encoder(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_encoder(%TypeReference{name: _name, path: _path}, _context) do
    PrinterResult.new("")
  end

  @impl JS2E.Printer.PrinterBehaviour
  @spec print_fuzzer(Types.typeDefinition(), Context.t()) :: PrinterResult.t()
  def print_fuzzer(%TypeReference{name: _name, path: _path}, _context) do
    PrinterResult.new("")
  end
end

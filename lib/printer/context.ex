defmodule JS2E.Printer.Context do
  @moduledoc """
  Contains the printing context used across all printers.
  """

  use TypedStruct
  alias JsonSchema.Types
  alias Types.SchemaDefinition

  typedstruct do
    field(:schema_def, SchemaDefinition.t(), enforce: true)
    field(:schema_dict, Types.schemaDictionary(), enforce: true)
    field(:module_name, String.t(), enforce: true)
  end

  @doc """
  Constructs a printing `Context`.
  """
  @spec new(SchemaDefinition.t(), Types.schemaDictionary(), String.t()) :: t
  def new(schema_def, schema_dict, module_name) do
    %__MODULE__{
      schema_def: schema_def,
      schema_dict: schema_dict,
      module_name: module_name
    }
  end
end

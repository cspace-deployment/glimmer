# frozen_string_literal: true

module SearchSummaryHelper
  # Shows a summary's list of values one per line. A comma followed by a space is
  # part of a value. The values are escaped.
  def summary_value(value)
    safe_join(value.to_s.split(/(?<=[a-zA-Z0-9.']),(?=[a-zA-Z0-9])/), tag.br)
  end
end

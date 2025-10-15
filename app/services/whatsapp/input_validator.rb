# frozen_string_literal: true

# require "date"

module Whatsapp
  module InputValidator
    extend self

    def validate_date_input(text)
      parts = text.downcase.split("to").map(&:strip)

      # 🗓 Single date
      if parts.size == 1
        begin
          date = Date.strptime(parts.first, "%d-%m-%Y")
        rescue ArgumentError
          return [false, "⚠️ Invalid date format. Please use DD-MM-YYYY."]
        end

        if date < Date.today
          return [false, "⚠️ Date cannot be in the past. Please enter today or a future date."] unless date == Date.today
        end

        return [true, date.strftime("%d-%m-%Y")]
      end

      # 📆 Date range
      if parts.size == 2
        begin
          from = Date.strptime(parts[0], "%d-%m-%Y")
          to = Date.strptime(parts[1], "%d-%m-%Y")
        rescue ArgumentError
          return [false, "⚠️ Invalid format. Use DD-MM-YYYY or DD-MM-YYYY to DD-MM-YYYY."]
        end

        if from < Date.today
          return [false, "⚠️ Start date cannot be in the past."]
        elsif to < from
          return [false, "⚠️ End date must be after start date."]
        end

        return [true, "#{from.strftime("%d-%m-%Y")} to #{to.strftime("%d-%m-%Y")}"]
      end

      [false, "⚠️ Invalid format. Use DD-MM-YYYY or DD-MM-YYYY to DD-MM-YYYY."]
    end

    def valid_quantity_list?(quantities, count)
      return [false, "⚠️ Please enter #{count} quantities separated by commas."] unless quantities.size == count

      unless quantities.all?(&:positive?)
        return [false, "⚠️ Quantities must be positive numbers."]
      end

      [true, quantities]
    end

    def validate_shift_input(text)
      shift = text.strip.downcase

      valid_shifts = %w[morning evening both]
      return [true, shift.capitalize] if valid_shifts.include?(shift)

      [false, "⚠️ Invalid shift. Please reply with *Morning*, *Evening*, or *Both* button."]
    end

    def validate_selected_product_numbers(input_ids, session, key)
      mapping = session.data[key] || []
      valid_indexes = mapping.map { |item| item["index"] }

      invalid = input_ids - valid_indexes
      return [false, "⚠️ Invalid selection: #{invalid.join(", ")}"] unless invalid.empty?

      selected_product_ids = mapping.select { |m| input_ids.include?(m["index"]) }.map { |m| m["product_id"] }

      [true, selected_product_ids]
    end
  end
end

# ==================== app/services/whatsapp_service.rb ====================
class WhatsappService
  GRAPH_BASE = "https://graph.facebook.com/v23.0"

  def self.send_request(tenant, payload)
    url = "#{GRAPH_BASE}/#{tenant.phone_number_id}/messages"
    headers = {
      "Authorization" => "Bearer #{tenant.access_token}",
      "Content-Type" => "application/json",
    }
    resp = HTTParty.post(url, body: payload.to_json, headers: headers)
    Rails.logger.error("\n***** [WhatsApp #{tenant.name} - #{tenant.id}] Response: #{resp.body} *****")
    resp
  end

  def self.send_text(tenant, to, text)
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "text",
      text: { body: text },
    }
    send_request(tenant, payload)
  end

  def self.send_list(tenant, to, header:, body:, button_text:, sections:)
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "interactive",
      interactive: {
        type: "list",
        header: { type: "text", text: header },
        body: { text: body },
        action: { button: button_text, sections: sections },
      },
    }
    send_request(tenant, payload)
  end

  def self.send_buttons(tenant, to, body:, buttons:)
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "interactive",
      interactive: {
        type: "button",
        body: { text: body },
        action: {
          buttons: buttons.map { |b| { type: "reply", reply: { id: b[:id], title: b[:title] } } },
        },
      },
    }
    send_request(tenant, payload)
  end

  # def self.send_catlog(tenant, to)
  #   payload = {
  #     messaging_product: "whatsapp",
  #     to: to,
  #     type: "interactive",
  #     interactive: {
  #       type: "product_list",
  #       header: { type: "text", text: "Our Product Menu" },
  #       body: { text: "Select an item to view details:" },
  #       footer: { text: "PurePani Catalog" },
  #       action: {
  #         catalog_id: "722860974113261", #As of now hard code, later we can get it from tenant
  #         sections: [
  #           {
  #             title: "Dairy Products",
  #             product_items: [
  #               { product_retailer_id: "va3imabww0" }, #As of now hard code, later we can get it from tenant
  #               { product_retailer_id: "cjxara8yg8" },
  #               { product_retailer_id: "77p4azrdm0" },
  #               { product_retailer_id: "0ruqpgfzpu" },
  #               { product_retailer_id: "3e6qwtwdk9" },
  #               { product_retailer_id: "uttiznr6ek" },
  #             ],
  #           },
  #         ],
  #       },
  #     },
  #   }

  #   send_request(tenant, payload)
  # end

  def self.send_catlog(tenant, to)
    payload = {
      messaging_product: "whatsapp",
      recipient_type: "individual",
      to: to,
      type: "interactive",
      interactive: {
        type: "catalog_message",
        body: {
          text: "Hello, Welcome to PurePani catlog! Thanks for your interest. Select an item to view details.",
        },
        action: {
          name: "catalog_message",
          parameters: {
            "thumbnail_product_retailer_id": "va3imabww0",
          },
        },
        footer: {
          text: "PurePani Catalog",
        },
      },
    }
    send_request(tenant, payload)
  end

  def self.send_interactive_greeting_menu(tenant, to)
    payload = {
      messaging_product: "whatsapp",
      recipient_type: "individual",
      to: to,
      type: "interactive",
      interactive: {
        type: "button",
        header: {
          type: "image",
          image: { link: "https://dc3cb62f00f3.ngrok-free.app/images/purepani.png" },
        },
        body: { text: "Welcome to PurePani! Please choose an option:" },
        footer: { text: "PurePani - Water Bussiness Solution" },
        action: {
          buttons: [
            {
              type: "reply",
              reply: { id: "VIEW_CATALOG", title: "View Products" },
            },
            {
              type: "reply",
              reply: { id: "REQUEST_LEAVE", title: "Request Leave" },
            },
            {
              type: "reply",
              reply: { id: "CHANGE_ORDER", title: "Change Order" },
            },
          ],
        },
      },
    }

    send_request(tenant, payload)
  end

  def self.send_interactive_order_confirmation(tenant, to, total, shift)
    order_id = SecureRandom.hex(4) # later replace with DB id
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "interactive",
      interactive: {
        type: "button",
        body: {
          text: "Your order total is ₹#{total}, scheduled for *#{shift.capitalize}* delivery. Do you want to confirm?",
        },
        action: {
          buttons: [
            { type: "reply", reply: { id: "CONFIRM_ORDER_#{order_id}", title: "Confirm" } },
            { type: "reply", reply: { id: "CANCEL_ORDER_#{order_id}", title: "Cancel" } },
          ],
        },
      },
    }

    send_request(tenant, payload)
  end

  def self.send_order_confirmed(tenant, to, order_id, shift)
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "text",
      text: {
        body: "Thank you! Your order ##{order_id} has been confirmed for *#{shift.capitalize}* delivery. We'll notify you once it's out for delivery.",
      },
    }
    send_request(tenant, payload)
  end

  def self.send_order_cancelled(tenant, to, order_id)
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "text",
      text: {
        body: "Your order ##{order_id} has been cancelled as per your request. If this was a mistake, reply *menu* to place a new order.",
      },
    }

    send_request(tenant, payload)
  end

  def self.send_shift_selection(tenant, to, total)
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "interactive",
      interactive: {
        type: "button",
        body: {
          text: "Your order total is ₹#{total}. Please choose your delivery shift:",
        },
        action: {
          buttons: [
            { type: "reply", reply: { id: "SHIFT_MORNING", title: "Morning" } },
            { type: "reply", reply: { id: "SHIFT_EVENING", title: "Evening" } },
          ],
        },
      },
    }
    send_request(tenant, payload)
  end

  def self.send_order_confirmation_with_shift(tenant, to, shift, order_data, product_items)
    total = product_items.sum { |item| item["quantity"].to_i * item["item_price"].to_f }
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "text",
      text: {
        body: "Your order (₹#{total}) is scheduled for *#{shift.capitalize}* delivery. Reply 'menu' to continue.",
      },
    }
    send_request(tenant, payload)
  end
end

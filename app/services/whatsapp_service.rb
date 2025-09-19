class WhatsappService
  GRAPH_BASE = "https://graph.facebook.com/v20.0"

  def self.send_request(tenant, payload)
    url = "#{GRAPH_BASE}/#{tenant.phone_number_id}/messages"
    headers = {
      "Authorization" => "Bearer #{tenant.access_token}",
      "Content-Type" => "application/json"
    }
    resp = HTTParty.post(url, body: payload.to_json, headers: headers)
    Rails.logger.error("\n***** [WhatsApp #{tenant.name} - #{tenant.id}] Response: #{resp.body} *****")
    WHATSAPP_LOGGER.error("***** [WhatsApp #{tenant.name} - #{tenant.id}] Response: #{resp.body} *****\n")
    resp
  end

  def self.send_text(tenant, to, text)
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "text",
      text: { body: text }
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
        action: { button: button_text, sections: sections }
      }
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
          buttons: buttons.map { |b| { type: "reply", reply: { id: b[:id], title: b[:title] } } }
        }
      }
    }
    send_request(tenant, payload)
  end

  def self.send_template(tenant, to, template)
    payload = {
      messaging_product: "whatsapp",
      to: to,
      type: "template",
      template: template
    }
    send_request(tenant, payload)
  end
end

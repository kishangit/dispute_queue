json.array! @daily_data do |data|
  json.date data[:date].strftime("%Y-%m-%d")
  json.count data[:count]
  json.total_amount_cents data[:total_amount_cents]
  json.total_amount data[:total_amount]
  json.average_amount data[:count] > 0 ? (data[:total_amount] / data[:count]) : 0
end

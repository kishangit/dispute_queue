json.overall do
  json.count @overall_count
  json.p50_days @overall_p50
  json.p90_days @overall_p90
  json.p50_hours (@overall_p50 * 24).round(1)
  json.p90_hours (@overall_p90 * 24).round(1)
end

json.weekly_data @weekly_data do |data|
  json.week_start data[:week_start].strftime("%Y-%m-%d")
  json.week_end data[:week_end].strftime("%Y-%m-%d")
  json.count data[:count]
  json.p50_days data[:p50_days]
  json.p90_days data[:p90_days]
  json.p50_hours data[:p50_hours]
  json.p90_hours data[:p90_hours]
end

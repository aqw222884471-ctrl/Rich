import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CurrencyService {
  static Map<String, double> rates = {
    'USD': 1.0,
    'TWD': 32.5,
    'JPY': 150.0,
    'CNY': 7.2,
    'EUR': 0.92,
    'KRW': 1330.0,
    'AUD': 1.5,
  };

  static Future<void> fetchRates([BuildContext? context]) async {
    await _loadFromCache();
    await _fetchFromWeb(context);
  }

  static Future<void> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? cachedData = prefs.getString('cached_rates');
      if (cachedData != null) {
        final Map<String, dynamic> decoded = json.decode(cachedData);
        decoded.forEach((key, value) {
          if (rates.containsKey(key)) {
            rates[key] = (value as num).toDouble();
          }
        });
      }
    } catch (e) {
      debugPrint('Cache error: $e');
    }
  }

  static Future<void> _fetchFromWeb(BuildContext? context) async {
    try {
      final response = await http.get(Uri.parse('https://open.er-api.com/v6/latest/USD'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final Map<String, dynamic> apiRates = data['rates'];
        if (apiRates.containsKey('TWD')) rates['TWD'] = (apiRates['TWD'] as num).toDouble();
        if (apiRates.containsKey('JPY')) rates['JPY'] = (apiRates['JPY'] as num).toDouble();
        
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_rates', json.encode(rates));
      }
    } catch (e) {
      debugPrint('Web error: $e');
    }
  }

  static double getRate(String currency) {
    if (currency == 'TWD') return 1.0;
    if (currency == 'USD') return rates['TWD'] ?? 32.5;
    double usdToTarget = rates[currency] ?? 1.0;
    double usdToTwd = rates['TWD'] ?? 32.5;
    if (usdToTarget == 0) return 0.0;
    return (1 / usdToTarget) * usdToTwd;
  }
}
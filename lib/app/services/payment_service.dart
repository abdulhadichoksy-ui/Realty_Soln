import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
// import 'package:flutter_stripe/flutter_stripe.dart'; // Disabled for testing
import 'package:cloud_functions/cloud_functions.dart';

class PaymentService {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<void> initPaymentSheet({required double amount, required String currency}) async {
    try {
      print('DEBUG: MOCK initPaymentSheet for amount: $amount $currency');
      // Simulate network delay
      await Future.delayed(const Duration(milliseconds: 800));
      print('DEBUG: MOCK initPaymentSheet SUCCESS');
    } catch (e) {
      print('Mock Stripe Init Error: $e');
      rethrow;
    }
  }

  Future<void> presentPaymentSheet() async {
    try {
      print('DEBUG: MOCK presentPaymentSheet');
      // Simulate user delay in payment UI
      await Future.delayed(const Duration(seconds: 1));
      print('DEBUG: MOCK payment SUCCESS');
    } catch (e) {
      print('Mock Error presenting payment sheet: $e');
      rethrow;
    }
  }
}

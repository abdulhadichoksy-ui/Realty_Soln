import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:realty_soln/app/services/firestore_service.dart';
import 'package:realty_soln/app/services/payment_service.dart';

class RentPaymentScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final Map<String, dynamic> propertyData;
  final String propertyId;

  const RentPaymentScreen({
    super.key, 
    required this.userData,
    required this.propertyData,
    required this.propertyId,
  });

  @override
  State<RentPaymentScreen> createState() => _RentPaymentScreenState();
}

class _RentPaymentScreenState extends State<RentPaymentScreen> {
  final PaymentService _paymentService = PaymentService();
  bool _isLoading = false;
  String _selectedPaymentMethod = 'card';

  Future<void> _handlePayment(double amount) async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Initialize payment sheet using the real backend integration
      await _paymentService.initPaymentSheet(
        amount: amount,
        currency: 'aed',
      );

      // Present payment sheet to user
      await _paymentService.presentPaymentSheet();
      
      // If we reach here, payment was successful
      // Record payment in Firestore
      await _recordPayment(amount);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment Successful! Thank you.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 4),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        String errorMessage = 'Payment failed: $e';
        Color backgroundColor = Colors.red;

        if (e.toString().contains('canceled')) {
          errorMessage = 'Payment canceled';
          backgroundColor = Colors.grey.shade700;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: backgroundColor,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  Future<void> _recordPayment(double amount) async {
    final tenantId = widget.userData['uid'];
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    
    await FirestoreService().recordRentPayment(
      tenantId: tenantId,
      propertyId: widget.propertyId,
      amount: amount,
      monthKey: monthKey,
    );
  }

  @override
  Widget build(BuildContext context) {
    double annualRent = 0.0;
    double monthlyRent = 0.0;
    String propertyName = "No Property Assigned";
    String unitNumber = "";
    String dueDate = "-";
    
    final data = widget.propertyData;
    annualRent = (data['rentAmount'] as num?)?.toDouble() ?? 0.0;
    monthlyRent = annualRent / 12;
    propertyName = data['name'] ?? "Unknown";
    unitNumber = data['unitNumber'] ?? "";
    if (data['nextDueDate'] != null) {
       dueDate = DateFormat('MMM d, yyyy').format(data['nextDueDate']);
    }
    
    final theme = Theme.of(context);
    
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Pay Rent"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(color: Colors.black, fontSize: 18, fontWeight: FontWeight.bold),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(10.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Amount Card - Boarding Pass Style
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Top Section
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      children: [
                        // Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "RealtySoln", 
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontSize: 20, 
                                fontWeight: FontWeight.bold,
                                fontStyle: FontStyle.italic,
                              )
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade100,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                "DUE",
                                style: TextStyle(
                                  color: Colors.orange.shade800,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        
                        // Amount Display
                        Column(
                          children: [
                            Text(
                              "Total Amount Due",
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "AED ${NumberFormat('#,##0.00').format(monthlyRent)}",
                              style: const TextStyle(
                                fontSize: 40,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1A1D1E),
                              ),
                            ),
                          ],
                        ),
                        
                        const SizedBox(height: 32),
                        
                        // Property and Due Date Info
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildInfoColumn("Property", propertyName, CrossAxisAlignment.start),
                            _buildInfoColumn("Due Date", dueDate, CrossAxisAlignment.end),
                          ],
                        ),
                      ],
                    ),
                  ),
                  
                  // Footer Section (Blue)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(32),
                        bottomRight: Radius.circular(32),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildFooterStat("Unit", unitNumber.isEmpty ? "-" : unitNumber),
                        Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                        _buildFooterStat("Type", "Monthly"),
                        Container(width: 1, height: 40, color: Colors.white.withOpacity(0.2)),
                        _buildFooterStat("Status", "Pending"),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // Payment Methods Section
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Payment Method",
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 16),
            
            _buildPaymentMethodCard(
              icon: Icons.credit_card_rounded,
              title: "Credit / Debit Card",
              subtitle: "Visa, Mastercard, Amex",
              value: 'card',
            ),
            const SizedBox(height: 12),
            _buildPaymentMethodCard(
              icon: Icons.apple,
              title: "Apple Pay",
              subtitle: "Fast and secure",
              value: 'apple',
            ),
            
            const SizedBox(height: 32),

            // Security Notice
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.green.shade200, width: 1),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock_outline, color: Colors.green.shade700, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "Secure payment powered by Stripe",
                      style: TextStyle(
                        color: Colors.green.shade700,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // Pay Button
            ElevatedButton(
              onPressed: _isLoading ? null : () => _handlePayment(monthlyRent),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 0,
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text("Pay Now", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String value,
  }) {
    final theme = Theme.of(context);
    final isSelected = _selectedPaymentMethod == value;
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedPaymentMethod = value;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? theme.colorScheme.primary : const Color(0xFFE5E7EB),
            width: isSelected ? 2 : 1.5,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(
                color: theme.colorScheme.primary.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected 
                    ? theme.colorScheme.primary.withOpacity(0.1)
                    : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                icon,
                color: isSelected ? theme.colorScheme.primary : Colors.grey.shade600,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: isSelected ? theme.colorScheme.primary : const Color(0xFF1A1D1E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.grey.shade500,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? theme.colorScheme.primary : Colors.grey.shade400,
                  width: 2,
                ),
                color: isSelected ? theme.colorScheme.primary : Colors.transparent,
              ),
              child: isSelected
                  ? const Icon(Icons.check, color: Colors.white, size: 16)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoColumn(String label, String value, CrossAxisAlignment alignment) {
    return Flexible(
      child: Column(
        crossAxisAlignment: alignment,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.grey.shade400, fontSize: 12, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1A1D1E), fontSize: 14),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildFooterStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.8),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

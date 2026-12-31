import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../data/booking_store.dart';
import '../data/sample_data.dart';
import '../data/showtime.dart';
import '../theme/app_theme.dart';
import '../widgets/primary_button.dart';

class PaymentScreen extends StatefulWidget {
  final Movie movie;
  final Showtime showtime;
  final List<String> seats;
  const PaymentScreen(
      {super.key,
      required this.movie,
      required this.showtime,
      required this.seats});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  int _method = 0;
  bool _processing = false;
  int get _total => bookingTotal(widget.movie, widget.seats.length);

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Payment',
                style: TextStyle(fontWeight: FontWeight.w700))),
        body: SafeArea(
          top: false,
          child: Form(
            key: _formKey,
            child: ListView(padding: const EdgeInsets.all(20), children: [
            _Panel(
                child: Column(children: [
              _row('Movie', widget.movie.title),
              _row('Show',
                  '${widget.showtime.showDate} - ${widget.showtime.showTime}'),
              _row('Hall', widget.showtime.hall),
              _row('Seats', widget.seats.join(', ')),
              _row('Service fee', 'Rs. 50'),
              const Divider(height: 22),
              _row('Total', 'Rs. $_total', bold: true),
            ])),
            const SizedBox(height: 20),
            const Text('Booking contact',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline)),
                validator: (v) => v == null || v.trim().length < 2
                    ? 'Enter the ticket holder name'
                    : null),
            const SizedBox(height: 12),
            TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                    labelText: 'Phone number',
                    hintText: '0300 1234567',
                    prefixIcon: Icon(Icons.phone_outlined)),
                validator: (v) {
                  final n = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  return n.length < 7 || n.length > 15
                      ? 'Enter a valid phone number'
                      : null;
                }),
            const SizedBox(height: 22),
            const Text('Payment method',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            for (final e in ['Debit / credit card', 'Easypaisa', 'JazzCash']
                .asMap()
                .entries)
              _PaymentMethod(
                  label: e.value,
                  selected: _method == e.key,
                  onTap: () => setState(() => _method = e.key)),
            if (_method == 0) ...[
              const SizedBox(height: 16),
              const TextField(
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: 'Card number',
                      hintText: '4242 4242 4242 4242')),
              const SizedBox(height: 12),
              const Row(children: [
                Expanded(
                    child: TextField(
                        decoration: InputDecoration(
                            labelText: 'Expiry', hintText: '08 / 28'))),
                SizedBox(width: 12),
                Expanded(
                    child: TextField(
                        obscureText: true,
                        decoration: InputDecoration(labelText: 'CVV')))
              ]),
            ],
            const SizedBox(height: 22),
            PrimaryButton(
                label: _processing
                    ? 'Confirming...'
                    : 'Confirm booking - Rs. $_total',
                onPressed: _processing ? null : _confirm),
          ]),
          ),
        ),
      );

  void _showBookingErrorDetails(BuildContext context, String details) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Booking error details'),
        content: SingleChildScrollView(
          child: SelectableText(
            details,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: const TextStyle(color: AppColors.muted)),
        Flexible(
            child: Text(value,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w600)))
      ]));

  Future<void> _confirm() async {
    if (!_formKey.currentState!.validate()) return;
    final bookedSeats = bookingStore
        .bookedSeatsFor(movie: widget.movie, showtime: widget.showtime)
        .where(widget.seats.contains)
        .toList();
    if (bookedSeats.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('These seats were just booked: ${bookedSeats.join(', ')}')));
      return;
    }
    setState(() => _processing = true);
    late final CinemaTicket ticket;
    try {
      ticket = await bookingStore.addTicket(
          customerName: _name.text,
          phoneNumber: _phone.text,
          movie: widget.movie,
          showtime: widget.showtime,
          seats: widget.seats);
    } catch (error) {
      debugPrint('Booking failed: $error');
      if (mounted) {
        setState(() => _processing = false);
        final message = friendlyBookingError(error);
        final details = error is FirebaseException
            ? 'Code: ${error.code}\nMessage: ${error.message ?? '-'}\n$error'
            : error.toString();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Booking could not be confirmed: $message'),
          action: SnackBarAction(
            label: 'Details',
            onPressed: () => _showBookingErrorDetails(context, details),
          ),
        ));
      }
      return;
    }
    if (!mounted) return;
    showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: const BorderSide(color: AppColors.red)),
              contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                    width: 68,
                    height: 68,
                    decoration: const BoxDecoration(
                        color: AppColors.red, shape: BoxShape.circle),
                    child:
                        const Icon(Icons.check, color: Colors.white, size: 38)),
                const SizedBox(height: 16),
                const Text('BOOKING CONFIRMED',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                    'Payment of Rs. $_total was received. Ticket ${ticket.token} for ${ticket.customerName}; seats ${ticket.seats.join(' and ')} are reserved for ${ticket.movie.title}, on ${ticket.showDate} at ${ticket.showTime}.',
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: AppColors.muted, height: 1.5)),
              ]),
              actionsPadding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              actions: [
                SizedBox(
                    width: double.infinity,
                    child: PrimaryButton(
                        label: 'View my tickets',
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          Navigator.of(context).pushReplacementNamed('/ticket');
                        })),
                SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst);
                        },
                        child: const Text('Back to home'))),
              ],
            ));
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(16)),
      child: child);
}

class _PaymentMethod extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _PaymentMethod(
      {required this.label, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? AppColors.red : AppColors.line)),
      leading: CircleAvatar(
          radius: 15,
          backgroundColor: selected ? AppColors.redSoft : AppColors.line,
          child: Icon(Icons.credit_card,
              size: 16, color: selected ? AppColors.red : AppColors.muted)),
      title: Text(label),
      trailing: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_off,
          color: selected ? AppColors.red : AppColors.muted));
}

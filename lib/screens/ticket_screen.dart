import 'package:flutter/material.dart';

import '../data/booking_store.dart';
import '../theme/app_theme.dart';
import '../widgets/primary_button.dart';

class TicketScreen extends StatelessWidget {
  const TicketScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('My tickets',
                style: TextStyle(fontWeight: FontWeight.w700))),
        body: AnimatedBuilder(
          animation: bookingStore,
          builder: (context, _) {
            final tickets = bookingStore.tickets;
            if (!bookingStore.isConnected) {
              return _TicketMessage(
                icon: Icons.lock_outline,
                title: 'Sign in to see your tickets',
                message:
                    'Your confirmed bookings will appear here after you sign in or continue as a guest.',
                onBack: () =>
                    Navigator.popUntil(context, (route) => route.isFirst),
              );
            }
            if (!bookingStore.hasLoaded) {
              return const Center(child: CircularProgressIndicator());
            }
            if (tickets.isEmpty) {
              return _TicketMessage(
                icon: bookingStore.loadError == null
                    ? Icons.confirmation_number_outlined
                    : Icons.error_outline,
                title: bookingStore.loadError == null
                    ? 'No tickets yet'
                    : 'Unable to load tickets',
                message: bookingStore.loadError ?? 'Your confirmed bookings will appear here, ordered by show time.',
                onBack: () =>
                    Navigator.popUntil(context, (route) => route.isFirst),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(18),
              itemCount: tickets.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                if (index == tickets.length) {
                  return PrimaryButton(
                      label: 'Back to home',
                      onPressed: () => Navigator.popUntil(
                          context, (route) => route.isFirst));
                }
                final ticket = tickets[index];
                return _TicketCard(ticket: ticket);
              },
            );
          },
        ),
      );
}

class _TicketCard extends StatelessWidget {
  final CinemaTicket ticket;
  const _TicketCard({required this.ticket});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
          color: AppColors.ink, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Crimson Cinemas · Saddar Branch',
                style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            Text(ticket.movie.title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('${ticket.customerName} · ${ticket.phoneNumber}',
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _Info('Date', ticket.showDate),
              _Info('Time', ticket.showTime),
              _Info('Hall', ticket.hall),
              _Info('Seats', ticket.seats.join(', ')),
            ]),
          ]),
        ),
        Container(height: 1, color: Colors.white24),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(children: [
            Container(
                width: 88,
                height: 88,
                color: Colors.white,
                child: const Icon(Icons.qr_code_2, size: 78)),
            const SizedBox(width: 16),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(ticket.token,
                      style: const TextStyle(
                          color: AppColors.red,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 7),
                  Text('Total: Rs. ${ticket.total}',
                      style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 5),
                  const Text('Show this token at the entrance gate.',
                      style: TextStyle(color: Colors.white70)),
                ])),
          ]),
        ),
      ]),
    );
  }
}

class _TicketMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onBack;

  const _TicketMessage({
    required this.icon,
    required this.title,
    required this.message,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 64, color: AppColors.muted),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 22),
            PrimaryButton(
                label: 'Back to home',
                onPressed: onBack),
          ]),
        ),
      );
}

class _Info extends StatelessWidget {
  final String label;
  final String value;
  const _Info(this.label, this.value);
  @override
  Widget build(BuildContext context) => Flexible(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 10)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11),
            overflow: TextOverflow.ellipsis),
      ]));
}

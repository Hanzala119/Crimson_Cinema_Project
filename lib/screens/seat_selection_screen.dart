import 'dart:async';

import 'package:flutter/material.dart';

import '../data/booking_store.dart';
import '../data/firestore_service.dart';
import '../data/sample_data.dart';
import '../data/showtime.dart';
import '../theme/app_theme.dart';
import '../widgets/primary_button.dart';
import 'payment_screen.dart';

class SeatSelectionScreen extends StatefulWidget {
  final Movie movie;
  final Showtime showtime;

  const SeatSelectionScreen({
    super.key,
    required this.movie,
    required this.showtime,
  });

  @override
  State<SeatSelectionScreen> createState() => _SeatSelectionScreenState();
}

class _SeatSelectionScreenState extends State<SeatSelectionScreen> {
  final Set<String> _selected = {};
  StreamSubscription<Set<String>>? _seatSubscription;
  Set<String> _remoteBooked = const <String>{};
  bool _seatLoading = true;
  bool _hasSeatData = false;
  Object? _seatError;

  @override
  void initState() {
    super.initState();
    _seatSubscription = FirestoreService.instance.watchBookedSeats(
      widget.showtime.id,
    ).listen(
      (seats) {
        if (!mounted) return;
        setState(() {
          _remoteBooked = seats;
          _seatLoading = false;
          _hasSeatData = true;
          _seatError = null;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _seatLoading = false;
          _seatError = error;
        });
      },
    );
  }

  @override
  void dispose() {
    _seatSubscription?.cancel();
    super.dispose();
  }

  void _toggle(String id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected =
        _selected.where((id) => !_remoteBooked.contains(id)).toList()..sort();
    final total = selected.length * widget.movie.price;
    final chosen = selected.join(', ');
    final justBooked =
        _selected.where((id) => _remoteBooked.contains(id)).toList();
    final availabilityLoading = _seatLoading;
    final availabilityError = _seatError != null;
    final availabilityBlocked =
        _seatLoading || (_seatError != null && !_hasSeatData);
    final canContinue = selected.isNotEmpty && !availabilityBlocked;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Column(
          children: [
            Text(widget.movie.title,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            Text(
              '${widget.showtime.showDate} · ${widget.showtime.showTime} · ${widget.showtime.hall}',
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSizes.pagePadding),
        child: Column(
          children: [
            Container(
              height: 34,
              margin: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.red, width: 4)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x47E50914), Color(0x00E50914)],
                ),
              ),
              child: const Text('SCREEN',
                  style: TextStyle(fontSize: 10, color: AppColors.muted)),
            ),
            if (availabilityLoading) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 6),
              const Text('Checking live seat availability...',
                  style: TextStyle(fontSize: 11, color: AppColors.muted)),
            ],
            if (availabilityError) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.redSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Could not load live seat availability. Check your connection and try again.',
                  style: TextStyle(fontSize: 12, color: AppColors.redDark),
                ),
              ),
            ],
            const SizedBox(height: 22),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  for (final row in seatRows)
                    _buildRow(row, _remoteBooked),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                _LegendItem(
                    color: AppColors.seatFree,
                    label: 'Available',
                    bordered: true),
                SizedBox(width: 16),
                _LegendItem(color: AppColors.red, label: 'Selected'),
                SizedBox(width: 16),
                _LegendItem(color: AppColors.seatBooked, label: 'Booked'),
              ],
            ),
            if (justBooked.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                '${justBooked.join(', ')} just got booked and was removed from your selection.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(AppSizes.pagePadding),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      selected.isEmpty
                          ? 'Select your seats'
                          : 'Seats: $chosen',
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ),
                  Text('Rs. $total',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: 'Continue to payment',
                onPressed: canContinue
                    ? () {
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => PaymentScreen(
                                    movie: widget.movie,
                                    showtime: widget.showtime,
                                    seats: selected)));
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRow(String row, Set<String> remoteBooked) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            child: Text(row,
                style: const TextStyle(fontSize: 10, color: AppColors.muted)),
          ),
          for (int n = 1; n <= seatsPerRow; n++) ...[
            if (n == 5) const SizedBox(width: 16),
            _buildSeat('$row$n', remoteBooked),
          ],
        ],
      ),
    );
  }

  Widget _buildSeat(String id, Set<String> remoteBooked) {
    final booked = bookingStore
            .bookedSeatsFor(movie: widget.movie, showtime: widget.showtime)
            .contains(id) ||
        remoteBooked.contains(id);
    final selected = _selected.contains(id) && !remoteBooked.contains(id);

    final Color color = booked
        ? AppColors.seatBooked
        : selected
            ? AppColors.red
            : AppColors.seatFree;

    return Semantics(
      button: true,
      label: booked ? '$id booked' : '$id available',
      child: GestureDetector(
        key: Key('seat-$id'),
        onTap: booked ? null : () => _toggle(id),
        child: Container(
          width: 30,
          height: 30,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(9),
              bottom: Radius.circular(5),
            ),
            border: Border.all(
              color: booked || selected ? color : const Color(0xFFD2D2D9),
            ),
          ),
          child: booked
              ? const Icon(Icons.close, size: 14, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool bordered;

  const _LegendItem({
    required this.color,
    required this.label,
    this.bordered = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border:
                bordered ? Border.all(color: const Color(0xFFD2D2D9)) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(fontSize: 10, color: AppColors.muted)),
      ],
    );
  }
}
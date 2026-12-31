const fs = require('fs');
const { initializeTestEnvironment } = require('@firebase/rules-unit-testing');
const { serverTimestamp } = require('firebase/firestore');

async function main() {
  const rules = fs.readFileSync('firestore.rules', 'utf8');
  const testEnv = await initializeTestEnvironment({
    projectId: 'demo-crimson',
    firestore: { rules },
  });

  const authOptions = { firebase: { sign_in_provider: 'anonymous' } };
  const db = testEnv.authenticatedContext('test-uid', authOptions).firestore();

  await db.collection('showtimes').doc('st1').set({
    id: 'st1', movieId: 'inception', movieTitle: 'Inception', hall: 'Hall 2',
    showDate: '23 Dec 2026', showTime: '9:00 PM', timeIndex: 5,
    bookingAvailable: true,
  });

  const bookingRef = db.collection('bookings').doc();
  const showtimeRef = db.collection('showtimes').doc('st1');
  const seatRef = showtimeRef.collection('seats').doc('A1');
  const uid = 'test-uid';

  try {
    await db.collection('test').doc('t1').set({ hello: 'world' });
    console.log('SIMPLE_WRITE: OK');
  } catch (e) {
    console.log('SIMPLE_WRITE: FAILED', e.code, e.message);
  }

  try {
    await db.runTransaction(async (transaction) => {
      const showtimeSnapshot = await transaction.get(showtimeRef);
      console.log('SHOWTIME_EXISTS:', showtimeSnapshot.exists);
      if (!showtimeSnapshot.exists) throw new Error('ShowtimeUnavailable');

      const seatSnap = await transaction.get(seatRef);
      console.log('SEAT_EXISTS:', seatSnap.exists);
      if (seatSnap.exists) throw new Error('SeatUnavailable');

      transaction.set(bookingRef, {
        userId: uid,
        isGuest: true,
        customerName: 'TestUser',
        phoneNumber: '03001234567',
        movieId: 'inception',
        movieTitle: 'Inception',
        movieSnapshot: { id: 'inception', title: 'Inception', genre: 'Action', duration: '2h 28m', rating: 8.8, story: 'test', price: 900, colors: [4294901760], posterUrl: 'http://example.com', bookingAvailable: true, isComingSoon: false, showDates: [], showTimesByDate: [] },
        showtimeId: 'st1',
        hall: 'Hall 2',
        showDate: '23 Dec 2026',
        showTime: '9:00 PM',
        timeIndex: 5,
        seats: ['A1'],
        total: 950,
        token: 'CC-TEST',
        bookedAt: serverTimestamp(),
      });

      transaction.set(seatRef, {
        seatId: 'A1',
        bookingId: bookingRef.id,
        userId: uid,
        bookedAt: serverTimestamp(),
      });
      console.log('TRANSACTION_SET_OK');
    });
    console.log('TRANSACTION: OK');
  } catch (e) {
    console.log('TRANSACTION: FAILED', e.code, e.message);
    console.log('STACK:', e.stack);
  }

  await testEnv.cleanup();
  process.exit(0);
}

main().catch((e) => { console.error('SCRIPT_ERROR', e); process.exit(1); });

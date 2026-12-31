const fs = require('fs');
const { initializeTestEnvironment } = require('@firebase/rules-unit-testing');

async function main() {
  const rules = fs.readFileSync('firestore.rules', 'utf8');
  const testEnv = await initializeTestEnvironment({
    projectId: 'demo-crimson',
    firestore: { rules },
  });

  const authOptions = { firebase: { sign_in_provider: 'anonymous' } };
  const db = testEnv.authenticatedContext('test-uid', authOptions).firestore();
  const { serverTimestamp } = require('firebase/firestore');

  const bookingRef = db.collection('bookings').doc('b1');
  const showtimeRef = db.collection('showtimes').doc('st1');
  const seatRef = showtimeRef.collection('seats').doc('A1');

  try {
    await db.runTransaction(async (transaction) => {
      transaction.set(bookingRef, {
        userId: 'test-uid',
        isGuest: true,
        customerName: 'TestUser',
        phoneNumber: '03001234567',
        movieId: 'inception',
        movieTitle: 'Inception',
        movieSnapshot: { id: 'inception', title: 'Inception' },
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
        bookingId: 'b1',
        userId: 'test-uid',
        bookedAt: serverTimestamp(),
      });
    });

    console.log('RULES_TEST:BOOKING_WRITE_OK');
    process.exitCode = 0;
  } catch (error) {
    console.error('RULES_TEST:BOOKING_WRITE_FAILED');
    console.error('code:', error.code);
    console.error('message:', error.message);
    process.exitCode = 1;
  } finally {
    await testEnv.cleanup();
  }
}

main().catch((error) => {
  console.error('RULES_TEST:SCRIPT_ERROR', error);
  process.exit(1);
});

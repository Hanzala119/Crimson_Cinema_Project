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
  const db = testEnv.authenticatedContext('diag-uid', authOptions).firestore();
  const uid = 'diag-uid';

  // Create showtime via admin (using test env unauthenticated context with admin-like bypass)
  // Actually, use the test env's unauthenticated context for showtime creation
  const adminDb = testEnv.unauthenticatedContext().firestore();
  // Rules require admin token for showtime writes, so use withSecurityRulesDisabled
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const adb = context.firestore();
    await adb.collection('showtimes').doc('st-diag').set({
      id: 'st-diag', movieId: 'inception', movieTitle: 'Inception', hall: 'Hall 2',
      showDate: '23 Dec 2026', showTime: '9:00 PM', timeIndex: 5, bookingAvailable: true,
    });
  });

  const showtimeRef = db.collection('showtimes').doc('st-diag');

  // Test 1: Direct write (no transaction)
  console.log('=== TEST 1: Direct write ===');
  try {
    const ref = db.collection('bookings').doc('direct-test');
    await ref.set({
      userId: uid, isGuest: true, customerName: 'Test', phoneNumber: '03001234567',
      movieId: 'inception', movieTitle: 'Inception', movieSnapshot: { id: 'inception', title: 'Inception' },
      showtimeId: 'st-diag', hall: 'Hall 2', showDate: '23 Dec 2026', showTime: '9:00 PM',
      timeIndex: 5, seats: ['A1'], total: 950, token: 'CC-TEST', bookedAt: serverTimestamp(),
    });
    console.log('DIRECT_WRITE: OK');
  } catch (e) {
    console.log('DIRECT_WRITE: FAILED', e.code, e.message);
  }

  // Test 2: Minimal transaction (single read + single write)
  console.log('=== TEST 2: Minimal transaction ===');
  try {
    await db.runTransaction(async (transaction) => {
      const snap = await transaction.get(showtimeRef);
      console.log('  SHOWTIME_EXISTS:', snap.exists);
      transaction.set(db.collection('bookings').doc('txn-test'), {
        userId: uid, isGuest: true, customerName: 'Test', phoneNumber: '03001234567',
        movieId: 'inception', movieTitle: 'Inception', movieSnapshot: { id: 'inception', title: 'Inception' },
        showtimeId: 'st-diag', hall: 'Hall 2', showDate: '23 Dec 2026', showTime: '9:00 PM',
        timeIndex: 5, seats: ['A1'], total: 950, token: 'CC-TEST', bookedAt: serverTimestamp(),
      });
      console.log('  TRANSACTION_SET_OK');
    });
    console.log('MINIMAL_TXN: OK');
  } catch (e) {
    console.log('MINIMAL_TXN: FAILED', e.code, e.message);
  }

  // Test 3: Full booking transaction (mirrors app implementation)
  console.log('=== TEST 3: Full booking transaction ===');
  try {
    const bookingRef = db.collection('bookings').doc();
    const seatRef = showtimeRef.collection('seats').doc('A1');
    await db.runTransaction(async (transaction) => {
      const showtimeSnapshot = await transaction.get(showtimeRef);
      console.log('  SHOWTIME_EXISTS:', showtimeSnapshot.exists);
      if (!showtimeSnapshot.exists) throw new Error('ShowtimeUnavailable');

      const seatSnap = await transaction.get(seatRef);
      console.log('  SEAT_EXISTS:', seatSnap.exists);
      if (seatSnap.exists) throw new Error('SeatUnavailable');

      transaction.set(bookingRef, {
        userId: uid, isGuest: true, customerName: 'TestUser', phoneNumber: '03001234567',
        movieId: 'inception', movieTitle: 'Inception',
        movieSnapshot: { id: 'inception', title: 'Inception', genre: 'Action', duration: '2h 28m', rating: 8.8, story: 'test', price: 900, colors: [4294901760], posterUrl: 'http://example.com', bookingAvailable: true, isComingSoon: false, showDates: [], showTimesByDate: [] },
        showtimeId: 'st-diag', hall: 'Hall 2', showDate: '23 Dec 2026', showTime: '9:00 PM',
        timeIndex: 5, seats: ['A1'], total: 950, token: 'CC-TEST', bookedAt: serverTimestamp(),
      });

      transaction.set(seatRef, {
        seatId: 'A1', bookingId: bookingRef.id, userId: uid, bookedAt: serverTimestamp(),
      });
      console.log('  TRANSACTION_SET_OK');
    });
    console.log('FULL_TXN: OK');
  } catch (e) {
    console.log('FULL_TXN: FAILED', e.code, e.message);
    console.log('  STACK:', e.stack);
  }

  await testEnv.cleanup();
  process.exit(0);
}

main().catch((e) => { console.error('SCRIPT_ERROR', e); process.exit(1); });

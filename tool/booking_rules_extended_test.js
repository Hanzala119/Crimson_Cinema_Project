const fs = require('fs');
const { initializeTestEnvironment } = require('@firebase/rules-unit-testing');

function buildMovieSnapshot() {
  const manifest = JSON.parse(fs.readFileSync('migration/movies.json', 'utf8'));
  const movie = manifest.movies[0].fields;
  const showTimesByDate = {};
  movie.showTimesByDate.forEach((times, idx) => {
    showTimesByDate[String(idx)] = times;
  });
  return { ...movie, showTimesByDate };
}

async function main() {
  const rules = fs.readFileSync('firestore.rules', 'utf8');
  const testEnv = await initializeTestEnvironment({
    projectId: 'demo-crimson',
    firestore: { rules },
  });

  // Seed a showtime document as admin (bypasses rules) so the app's transaction check passes.
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await context.firestore().collection('showtimes').doc('st1').set({
      movieId: 'inception',
      movieTitle: 'Inception',
      hall: 'Hall 2',
      showDate: '16 Jan 2027',
      showTime: '5:30 PM',
      timeIndex: 0,
      bookingAvailable: true,
    });
  });

  const movieSnapshot = buildMovieSnapshot();
  const guestAuth = { firebase: { sign_in_provider: 'anonymous' } };
  const guestDb = testEnv.authenticatedContext('guest-uid', guestAuth).firestore();
  const emailAuth = { email: 'user@example.com', firebase: { sign_in_provider: 'password' } };
  const emailDb = testEnv.authenticatedContext('email-uid', emailAuth).firestore();
  const { serverTimestamp } = require('firebase/firestore');

  const bookingRef = guestDb.collection('bookings').doc('b1');
  const showtimeRef = guestDb.collection('showtimes').doc('st1');
  const seatRef = showtimeRef.collection('seats').doc('A1');

  // First booking (guest): should succeed with full Firestore-safe movieSnapshot.
  try {
    await guestDb.runTransaction(async (transaction) => {
      const showtimeSnapshot = await transaction.get(showtimeRef);
      if (!showtimeSnapshot.exists) throw new Error('showtime missing');
      const seatSnapshot = await transaction.get(seatRef);
      if (seatSnapshot.exists) throw new Error('seat already booked');
      transaction.set(bookingRef, {
        userId: 'guest-uid',
        isGuest: true,
        customerName: 'Guest User',
        phoneNumber: '03001234567',
        movieId: 'inception',
        movieTitle: 'Inception',
        movieSnapshot,
        showtimeId: 'st1',
        hall: 'Hall 2',
        showDate: '16 Jan 2027',
        showTime: '5:30 PM',
        timeIndex: 0,
        seats: ['A1'],
        total: 950,
        token: 'CC-GUEST001',
        bookedAt: serverTimestamp(),
      });
      transaction.set(seatRef, {
        seatId: 'A1',
        bookingId: 'b1',
        userId: 'guest-uid',
        bookedAt: serverTimestamp(),
      });
    });
    console.log('RULES_TEST:GUEST_BOOKING_OK');
  } catch (error) {
    console.error('RULES_TEST:GUEST_BOOKING_FAILED', error.code, error.message);
    process.exitCode = 1;
  }

  // Second booking (email/password authenticated user, different seat): should succeed.
  const emailBookingRef = emailDb.collection('bookings').doc('b-email');
  const emailShowtimeRef = emailDb.collection('showtimes').doc('st1');
  const emailSeatRef = emailShowtimeRef.collection('seats').doc('A2');
  try {
    await emailDb.runTransaction(async (transaction) => {
      const showtimeSnapshot = await transaction.get(emailShowtimeRef);
      if (!showtimeSnapshot.exists) throw new Error('showtime missing');
      const seatSnapshot = await transaction.get(emailSeatRef);
      if (seatSnapshot.exists) throw new Error('seat already booked');
      transaction.set(emailBookingRef, {
        userId: 'email-uid',
        isGuest: false,
        customerName: 'Email User',
        phoneNumber: '03009876543',
        movieId: 'inception',
        movieTitle: 'Inception',
        movieSnapshot,
        showtimeId: 'st1',
        hall: 'Hall 2',
        showDate: '16 Jan 2027',
        showTime: '5:30 PM',
        timeIndex: 0,
        seats: ['A2'],
        total: 950,
        token: 'CC-EMAIL001',
        bookedAt: serverTimestamp(),
      });
      transaction.set(emailSeatRef, {
        seatId: 'A2',
        bookingId: 'b-email',
        userId: 'email-uid',
        bookedAt: serverTimestamp(),
      });
    });
    console.log('RULES_TEST:EMAIL_BOOKING_OK');
  } catch (error) {
    console.error('RULES_TEST:EMAIL_BOOKING_FAILED', error.code, error.message);
    process.exitCode = 1;
  }

  // Duplicate booking for the same seat (A1): must fail.
  const bookingRef2 = emailDb.collection('bookings').doc('b2');
  const seatRef2 = emailShowtimeRef.collection('seats').doc('A1');
  try {
    await emailDb.runTransaction(async (transaction) => {
      const seatSnapshot = await transaction.get(seatRef2);
      if (seatSnapshot.exists) throw new Error('seat already booked');
      transaction.set(bookingRef2, {
        userId: 'email-uid',
        isGuest: false,
        customerName: 'Email User',
        phoneNumber: '03009876543',
        movieId: 'inception',
        movieTitle: 'Inception',
        movieSnapshot,
        showtimeId: 'st1',
        hall: 'Hall 2',
        showDate: '16 Jan 2027',
        showTime: '5:30 PM',
        timeIndex: 0,
        seats: ['A1'],
        total: 950,
        token: 'CC-DUP00001',
        bookedAt: serverTimestamp(),
      });
      transaction.set(seatRef2, {
        seatId: 'A1',
        bookingId: 'b2',
        userId: 'email-uid',
        bookedAt: serverTimestamp(),
      });
    });
    console.error('RULES_TEST:DUPLICATE_BOOKING_UNEXPECTEDLY_SUCCEEDED');
    process.exitCode = 1;
  } catch (error) {
    console.log('RULES_TEST:DUPLICATE_BOOKING_CORRECTLY_REJECTED');
  }

  // Verify the resulting documents.
  try {
    const guestBookingDoc = await guestDb.collection('bookings').doc('b1').get();
    const guestSeatDoc = await showtimeRef.collection('seats').doc('A1').get();
    const emailBookingDoc = await emailDb.collection('bookings').doc('b-email').get();
    const emailSeatDoc = await emailShowtimeRef.collection('seats').doc('A2').get();
    console.log('RULES_TEST:GUEST_BOOKING_DOC_EXISTS=' + guestBookingDoc.exists);
    console.log('RULES_TEST:GUEST_SEAT_DOC_EXISTS=' + guestSeatDoc.exists);
    console.log('RULES_TEST:EMAIL_BOOKING_DOC_EXISTS=' + emailBookingDoc.exists);
    console.log('RULES_TEST:EMAIL_SEAT_DOC_EXISTS=' + emailSeatDoc.exists);
    if (!guestBookingDoc.exists || !guestSeatDoc.exists || !emailBookingDoc.exists || !emailSeatDoc.exists) {
      console.error('RULES_TEST:VERIFICATION_FAILED');
      process.exitCode = 1;
    }
    let duplicateExists = false;
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const snap = await context.firestore().collection('bookings').doc('b2').get();
      duplicateExists = snap.exists;
    });
    console.log('RULES_TEST:DUPLICATE_BOOKING_DOC_EXISTS=' + duplicateExists);
    if (duplicateExists) {
      console.error('RULES_TEST:ATOMICITY_FAILED_DUPLICATE_BOOKING_CREATED');
      process.exitCode = 1;
    }
    if (process.exitCode !== 1) console.log('RULES_TEST:ALL_CHECKS_PASSED');
  } catch (error) {
    console.error('RULES_TEST:VERIFICATION_ERROR', error.message);
    process.exitCode = 1;
  } finally {
    await testEnv.cleanup();
  }
}

main().catch((error) => {
  console.error('RULES_TEST:SCRIPT_ERROR', error);
  process.exit(1);
});

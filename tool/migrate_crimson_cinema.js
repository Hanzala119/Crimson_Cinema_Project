const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const manifestPath = path.join(root, 'migration', 'movies.json');
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
const CUTOFF_ISO = '2026-12-22';

const args = process.argv.slice(2);
const has = (...names) => names.some((name) => args.includes(name));
const value = (name) => {
  const inline = args.find((arg) => arg.startsWith(`${name}=`));
  if (inline) return inline.slice(name.length + 1);
  const index = args.indexOf(name);
  return index >= 0 ? args[index + 1] : null;
};

const months = {
  Jan: 1,
  Feb: 2,
  Mar: 3,
  Apr: 4,
  May: 5,
  Jun: 6,
  Jul: 7,
  Aug: 8,
  Sep: 9,
  Oct: 10,
  Nov: 11,
  Dec: 12,
};

function toIso(displayDate) {
  const parts = displayDate.trim().split(/\s+/);
  if (parts.length !== 3) throw new Error(`Invalid date: ${displayDate}`);
  const day = Number(parts[0]);
  const month = months[parts[1]];
  const year = Number(parts[2]);
  if (!Number.isInteger(day) || !month || !Number.isInteger(year)) {
    throw new Error(`Invalid date: ${displayDate}`);
  }
  return `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
}

function to24h(displayTime) {
  const match = /^(\d{1,2}):(\d{2})\s*(AM|PM)$/i.exec(displayTime.trim());
  if (!match) throw new Error(`Invalid time: ${displayTime}`);
  let hour = Number(match[1]);
  const minute = match[2];
  const meridiem = match[3].toUpperCase();
  if (meridiem === 'PM' && hour !== 12) hour += 12;
  if (meridiem === 'AM' && hour === 12) hour = 0;
  return `${String(hour).padStart(2, '0')}:${minute}`;
}

function buildPlan(manifest) {
  const docs = [];
  let skippedShowtimes = 0;
  for (const entry of manifest.movies) {
    const movie = entry.fields;
    if (movie.showDates.length !== 2) {
      throw new Error(`${entry.path}: expected 2 showDates`);
    }
    if (movie.showTimesByDate.length !== 2) {
      throw new Error(`${entry.path}: expected 2 showTimesByDate rows`);
    }
    for (let day = 0; day < movie.showTimesByDate.length; day += 1) {
      if (movie.showTimesByDate[day].length !== 3) {
        throw new Error(`${entry.path}: expected 3 times per date`);
      }
    }
    docs.push({ path: entry.path, fields: movie, kind: 'movie' });
    for (let day = 0; day < movie.showDates.length; day += 1) {
      const showDate = movie.showDates[day];
      for (let slot = 0; slot < 3; slot += 1) {
        const timeIndex = day * 3 + slot;
        const showTime = movie.showTimesByDate[day][slot];
        const date = toIso(showDate);
        if (date < CUTOFF_ISO) {
          skippedShowtimes += 1;
          continue;
        }
        const id = `${movie.id}-${showDate.replace(/[^A-Za-z0-9]/g, '-')}-${
          timeIndex % 3
        }`;
        docs.push({
          path: `showtimes/${id}`,
          fields: {
            id,
            movieId: movie.id,
            movieTitle: movie.title,
            hall: 'Hall 2',
            showDate,
            showTime,
            timeIndex,
            date,
            time: to24h(showTime),
            bookingAvailable: movie.bookingAvailable,
          },
          kind: 'showtime',
        });
      }
    }
  }
  return { docs, skippedShowtimes };
}

function stable(value) {
  if (Array.isArray(value)) return `[${value.map(stable).join(',')}]`;
  if (value && typeof value === 'object') {
    return `{${Object.keys(value)
      .sort()
      .map((key) => `${JSON.stringify(key)}:${stable(value[key])}`)
      .join(',')}}`;
  }
  return JSON.stringify(value);
}

const builtPlan = buildPlan(manifest);
const plan = builtPlan.docs;
const skippedShowtimes = builtPlan.skippedShowtimes;
const movies = plan.filter((doc) => doc.kind === 'movie');
const showtimes = plan.filter((doc) => doc.kind === 'showtime');

function validatePlan(plan, manifest) {
  const errors = [];
  const movieDocs = plan.filter((doc) => doc.kind === 'movie');
  const showtimeDocs = plan.filter((doc) => doc.kind === 'showtime');
  const moviesById = new Map();

  if (movieDocs.length !== 13) {
    errors.push(`Expected 13 movies, found ${movieDocs.length}`);
  }
  if (showtimeDocs.length !== 78) {
    errors.push(`Expected 78 future showtimes, found ${showtimeDocs.length}`);
  }

  for (const doc of movieDocs) {
    const movie = doc.fields;
    const id = movie.id;
    if (!id) errors.push(`Movie at ${doc.path} is missing id`);
    if (moviesById.has(id)) errors.push(`Duplicate movie id: ${id}`);
    moviesById.set(id, movie);
    if (doc.path !== `movies/${id}`) {
      errors.push(`Movie path mismatch: ${doc.path} != movies/${id}`);
    }
    for (const key of [
      'title',
      'genre',
      'duration',
      'rating',
      'story',
      'price',
      'colors',
      'posterUrl',
      'bookingAvailable',
      'isComingSoon',
      'showDates',
      'showTimesByDate',
    ]) {
      if (!(key in movie)) errors.push(`Movie ${id} is missing ${key}`);
    }
    if (movie.showDates?.length !== 2) {
      errors.push(`Movie ${id} must have 2 showDates`);
    }
    if (movie.showTimesByDate?.length !== 2) {
      errors.push(`Movie ${id} must have 2 showTimesByDate rows`);
    }
    for (const times of movie.showTimesByDate ?? []) {
      if (times?.length !== 3) {
        errors.push(`Movie ${id} must have 3 times per show date`);
      }
    }
  }

  const seenShowtimeIds = new Set();
  for (const doc of showtimeDocs) {
    const showtime = doc.fields;
    const id = showtime.id;
    if (!id) {
      errors.push(`Showtime at ${doc.path} is missing id`);
      continue;
    }
    if (seenShowtimeIds.has(id)) errors.push(`Duplicate showtime id: ${id}`);
    seenShowtimeIds.add(id);
    if (doc.path !== `showtimes/${id}`) {
      errors.push(`Showtime path mismatch: ${doc.path} != showtimes/${id}`);
    }
    const movie = moviesById.get(showtime.movieId);
    if (!movie) {
      errors.push(`Showtime ${id} references missing movie ${showtime.movieId}`);
      continue;
    }
    if (showtime.movieTitle !== movie.title) {
      errors.push(`Showtime ${id} movieTitle does not match ${movie.id}`);
    }
    if (showtime.bookingAvailable !== movie.bookingAvailable) {
      errors.push(`Showtime ${id} bookingAvailable does not match ${movie.id}`);
    }
    if (showtime.hall !== 'Hall 2') {
      errors.push(`Showtime ${id} must use Hall 2`);
    }
    if (showtime.date !== toIso(showtime.showDate)) {
      errors.push(`Showtime ${id} has an invalid date`);
    }
    if (showtime.time !== to24h(showtime.showTime)) {
      errors.push(`Showtime ${id} has an invalid time`);
    }
    if (showtime.date < CUTOFF_ISO) {
      errors.push(`Showtime ${id} is before ${CUTOFF_ISO}`);
    }
    const dayIndex = movie.showDates.indexOf(showtime.showDate);
    const slotIndex =
      dayIndex >= 0 ? movie.showTimesByDate[dayIndex].indexOf(showtime.showTime) : -1;
    if (dayIndex < 0 || slotIndex < 0) {
      errors.push(`Showtime ${id} does not exist in ${movie.id}'s schedule`);
      continue;
    }
    const expectedTimeIndex = dayIndex * 3 + slotIndex;
    if (showtime.timeIndex !== expectedTimeIndex) {
      errors.push(
        `Showtime ${id} timeIndex ${showtime.timeIndex} != expected ${expectedTimeIndex}`,
      );
    }
    const expectedId = `${movie.id}-${showtime.showDate.replace(
      /[^A-Za-z0-9]/g,
      '-',
    )}-${showtime.timeIndex % 3}`;
    if (id !== expectedId) {
      errors.push(`Showtime ${id} has an unstable document id`);
    }
  }

  return errors;
}

function validateOrExit() {
  const errors = validatePlan(plan, manifest);
  if (errors.length > 0) {
    console.error('Verification FAILED:');
    for (const error of errors) console.error(`- ${error}`);
    process.exit(1);
  }
}

if (has('--verify')) {
  validateOrExit();
  console.log(
    `Verification PASSED: ${movies.length} movies, ${showtimes.length} showtimes, ${plan.length} documents.`,
  );
  console.log(`All showtimes are on or after ${CUTOFF_ISO}.`);
  console.log(`Skipped ${skippedShowtimes} showtime(s) before ${CUTOFF_ISO}.`);
  const countsByMovie = new Map();
  for (const doc of showtimes) {
    const movieId = doc.fields.movieId;
    countsByMovie.set(movieId, (countsByMovie.get(movieId) ?? 0) + 1);
  }
  console.log('Showtimes per movie:');
  for (const doc of movies) {
    console.log(`  ${doc.fields.id}: ${countsByMovie.get(doc.fields.id) ?? 0}`);
  }
  process.exit(0);
}

if (has('--print-plan', '--print-docs')) {
  console.log(`Movies: ${movies.length}`);
  console.log(`Showtimes: ${showtimes.length}`);
  console.log(`Skipped showtimes before ${CUTOFF_ISO}: ${skippedShowtimes}`);
  console.log(`Total planned documents: ${plan.length}`);
  if (has('--print-docs')) {
    for (const doc of plan) console.log(JSON.stringify(doc));
  } else {
    console.log('Sample movie:');
    console.log(JSON.stringify(movies[0], null, 2));
    console.log('Sample showtime:');
    console.log(JSON.stringify(showtimes[0], null, 2));
  }
  process.exit(0);
}

const write = has('--write');
const update = has('--update');
const projectId = value('--project') || manifest.projectId;
const serviceAccount =
  value('--service-account') || process.env.GOOGLE_APPLICATION_CREDENTIALS || null;

function connect() {
  let admin;
  try {
    admin = require('firebase-admin');
  } catch (error) {
    console.error('firebase-admin is not installed. Run: npm.cmd install');
    process.exit(2);
  }
  if (!serviceAccount) {
    console.error('Missing service account. Set GOOGLE_APPLICATION_CREDENTIALS or pass --service-account <path>.');
    process.exit(2);
  }
  admin.initializeApp({
    credential: admin.credential.cert(
      JSON.parse(fs.readFileSync(serviceAccount, 'utf8')),
    ),
    projectId,
  });
  return admin.firestore();
}

async function compare(db) {
  const existing = new Map();
  for (const doc of plan) {
    const snapshot = await db.doc(doc.path).get();
    if (snapshot.exists) existing.set(doc.path, snapshot.data());
  }
  const creates = plan.filter((doc) => !existing.has(doc.path));
  const conflicts = plan.filter(
    (doc) =>
      existing.has(doc.path) &&
      stable(existing.get(doc.path)) !== stable(doc.fields),
  );
  const unchanged = plan.filter(
    (doc) => existing.has(doc.path) && stable(existing.get(doc.path)) === stable(doc.fields),
  );
  return { creates, conflicts, unchanged, updates: update ? conflicts : [] };
}

function report(result, writing) {
  const { creates, conflicts, unchanged, updates } = result;
  console.log(`Planned: ${plan.length} (${movies.length} movies, ${showtimes.length} showtimes)`);
  console.log(`Creates: ${creates.length}`);
  console.log(`Unchanged: ${unchanged.length}`);
  console.log(`Conflicts: ${conflicts.length}`);
  if (writing) console.log(`Updates (with --update): ${updates.length}`);
  if (creates.length > 0) {
    console.log('Creates:');
    for (const doc of creates) console.log(`  + ${doc.path}`);
  }
  if (unchanged.length > 0) {
    console.log('Unchanged:');
    for (const doc of unchanged) console.log(`  = ${doc.path}`);
  }
  if (conflicts.length > 0) {
    console.log('Conflicts:');
    for (const doc of conflicts) console.log(`  ! ${doc.path}`);
  }
  if (updates.length > 0) {
    console.log('Updates (with --update):');
    for (const doc of updates) console.log(`  ~ ${doc.path}`);
  }
}

async function verifyLive(db) {
  const movieSnapshots = await db.collection('movies').get();
  const showtimeSnapshots = await db.collection('showtimes').get();
  const liveDocs = [
    ...movieSnapshots.docs.map((doc) => ({
      path: doc.ref.path,
      fields: doc.data(),
      kind: 'movie',
    })),
    ...showtimeSnapshots.docs.map((doc) => ({
      path: doc.ref.path,
      fields: doc.data(),
      kind: 'showtime',
    })),
  ];
  const errors = validatePlan(liveDocs, manifest);
  const planByPath = new Map(plan.map((doc) => [doc.path, doc]));
  const liveByPath = new Map(liveDocs.map((doc) => [doc.path, doc]));
  const missing = plan
    .filter((doc) => !liveByPath.has(doc.path))
    .map((doc) => doc.path);
  const mismatched = plan
    .filter(
      (doc) =>
        liveByPath.has(doc.path) &&
        stable(liveByPath.get(doc.path).fields) !== stable(doc.fields),
    )
    .map((doc) => doc.path);
  const unexpected = liveDocs
    .filter((doc) => !planByPath.has(doc.path))
    .map((doc) => doc.path);
  if (missing.length > 0) {
    errors.push(`Missing planned documents: ${missing.join(', ')}`);
  }
  if (mismatched.length > 0) {
    errors.push(`Mismatched documents: ${mismatched.join(', ')}`);
  }
  if (unexpected.length > 0) {
    errors.push(`Unexpected documents: ${unexpected.join(', ')}`);
  }
  console.log(`Live movies: ${movieSnapshots.size}`);
  console.log(`Live showtimes: ${showtimeSnapshots.size}`);
  console.log(`Planned documents found: ${plan.length - missing.length}`);
  console.log(`Missing: ${missing.length}`);
  console.log(`Mismatched: ${mismatched.length}`);
  console.log(`Unexpected: ${unexpected.length}`);
  if (errors.length > 0) {
    console.error('LIVE VERIFICATION FAILED:');
    for (const error of errors) console.error(`- ${error}`);
    process.exit(1);
  }
  console.log(
    'LIVE VERIFICATION PASSED: 13 movies, 78 showtimes, 91 planned documents match.',
  );
}

async function main() {
  validateOrExit();

  if (has('--verify-live')) {
    const db = connect();
    await verifyLive(db);
    process.exit(0);
  }

  if (!write) {
    if (!serviceAccount) {
      console.log('Dry run: no writes performed.');
      console.log('Provide GOOGLE_APPLICATION_CREDENTIALS or --service-account <path> to compare existing documents.');
      process.exit(0);
    }
    const db = connect();
    const result = await compare(db);
    report(result, false);
    console.log('DRY RUN: no writes performed.');
    if (result.conflicts.length > 0) {
      console.log('Conflicts found. Review them; do not run --write without resolution. --update is not approved.');
    }
    process.exit(0);
  }

  const db = connect();
  const result = await compare(db);
  report(result, true);
  if (!update && result.conflicts.length > 0) {
    console.log('Refusing to write. Re-run with --update to overwrite conflicting documents.');
    process.exit(3);
  }
  const toWrite = [...result.creates, ...result.updates];
  for (let index = 0; index < toWrite.length; index += 400) {
    const batch = db.batch();
    const chunk = toWrite.slice(index, index + 400);
    for (const doc of chunk) batch.set(db.doc(doc.path), doc.fields);
    await batch.commit();
  }
  console.log(`Wrote: ${toWrite.length} documents.`);
  console.log('No bookings or seat documents were touched.');
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
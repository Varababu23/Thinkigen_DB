const fs = require('fs');

function parseCSV(content) {
    const lines = content.replace(/^\uFEFF/, '').trim().split(/\r?\n/);
    const headers = lines[0].split(',').map(h => h.trim());
    return lines.slice(1).map(line => {
        const values = line.split(',');
        const obj = {};
        headers.forEach((h, i) => obj[h] = values[i] ? values[i].trim() : null);
        return obj;
    });
}

const tt = parseCSV(fs.readFileSync('THINKIGEN DATABASE/database/47 SQL Outputs/[management_schema].[timetable].csv', 'utf8'));
const ttp = parseCSV(fs.readFileSync('THINKIGEN DATABASE/database/47 SQL Outputs/[management_schema].[timetable_period].csv', 'utf8'));
const tsa = parseCSV(fs.readFileSync('THINKIGEN DATABASE/database/47 SQL Outputs/[teachers_schema].[teacher_subject_assignment].csv', 'utf8'));
const subjects = parseCSV(fs.readFileSync('THINKIGEN DATABASE/database/47 SQL Outputs/[management_schema].[subject].csv', 'utf8'));

console.log('Timetable rows:', tt.length);
console.log('Timetable periods rows in CSV:', ttp.length);
console.log('TSA rows:', tsa.length);

// In the CSV, periods were from 2026-08-24 to 2026-08-29.
// But in user's full DB, add_two_months_timetable_data.sql added dates up to 2026-12-19!
// Let's test with both full 2-month dates (2026-10-19 to 2026-12-19) and base dates.

const testDates = [];
let d = new Date('2026-10-19');
const endD = new Date('2026-12-19');
while (d <= endD) {
    if (d.getDay() !== 0) testDates.push(d.toISOString().slice(0, 10));
    d.setDate(d.getDate() + 1);
}

const today = '2026-11-25';
const past = testDates.filter(x => x <= today);
const future = testDates.filter(x => x > today);

console.log('Past instructional dates:', past.length, 'Min:', past[0], 'Max:', past[past.length - 1]);
console.log('Future instructional dates:', future.length, 'Min:', future[0], 'Max:', future[future.length - 1]);

// Map 7 cycles:
function getCycleDates(pastList, futureList) {
    const pLen = pastList.length;
    const fLen = futureList.length;
    return [
        pastList[Math.floor((pLen - 1) * 0.10)],
        pastList[Math.floor((pLen - 1) * 0.30)],
        pastList[Math.floor((pLen - 1) * 0.55)],
        pastList[Math.floor((pLen - 1) * 0.75)],
        pastList[pLen - 1], // Most recent before/on today
        futureList[Math.floor((fLen - 1) * 0.35)],
        futureList[fLen - 1] // Last timetable date!
    ];
}

const cycleDates = getCycleDates(past, future);
console.log('Assigned Cycle Dates:');
cycleDates.forEach((cd, i) => console.log('  Cycle ' + (i+1) + ': ' + cd + (cd <= today ? ' (PAST / CONDUCTED)' : ' (FUTURE / PENDING)')));

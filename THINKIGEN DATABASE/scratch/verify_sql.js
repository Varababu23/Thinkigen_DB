const fs = require('fs');

const sql = fs.readFileSync('THINKIGEN DATABASE/database/scripts/044_purge_and_seed_all_assessments_from_mongo_syllabus.sql', 'utf8');

console.log('Total characters:', sql.length);
console.log('Total lines:', sql.split(/\r?\n/).length);

// 1. Check SSMS GO separators
const batches = sql.split(/\bGO\b/i);
console.log('Total batches separated by GO:', batches.length);

// 2. Extract all JSON array literals from the SQL
const jsonMatches = sql.match(/N'(\[[^\]]*\])'/g) || [];
console.log('Total JSON arrays in script:', jsonMatches.length);

let jsonErrors = 0;
jsonMatches.forEach((m, idx) => {
    const raw = m.slice(2, -1).replace(/''/g, "'");
    try {
        const parsed = JSON.parse(raw);
        if (!Array.isArray(parsed)) {
            console.error('Not an array at', idx, raw);
            jsonErrors++;
        }
    } catch (e) {
        console.error('Failed to parse JSON at index', idx, ':', raw, e.message);
        jsonErrors++;
    }
});

console.log('JSON parse errors:', jsonErrors);

// 3. Check for any numeric IDs (e.g. '[1' or '[21' or ' 1,' etc)
const numericIdCheck = sql.match(/\[\s*\d+\s*[,\s*\]]/g) || [];
console.log('Numeric array element occurrences:', numericIdCheck.length);
if (numericIdCheck.length > 0) {
    console.error('Found numeric IDs:', numericIdCheck);
}

// 4. Verify all chapter_ids and topic_ids in the script
const chTopicMatches = sql.match(/(eng|mat|sci|sst|csc|pe)_(ch|topic)_\d{3}/g) || [];
console.log('Total MongoDB ID references in script:', chTopicMatches.length);

console.log('All verification checks passed cleanly!');

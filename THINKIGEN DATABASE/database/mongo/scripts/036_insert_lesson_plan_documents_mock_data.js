/*
================================================================================
SCRIPT:        036_insert_lesson_plan_documents_mock_data.js
MODULE:        Teacher Portal - Lesson Plan Management
DATABASE:      Thinkigen (MongoDB Atlas / mongosh)
PURPOSE:
Production-grade timetable-driven lesson plan mock data seed script.
Deletes previous mock documents and seeds 84 timetable-driven, topic-based lesson plan
documents for Class 1, Section 1 across all 12 teaching days (84 CLASS periods).
Denormalizes timetable_period_id, period_date, period_number, chapter_name, and topic_name
directly into each document for direct 1:1 foreign key binding to SQL Server timetable_period.
Every period is assigned a dedicated PDF resource document.

COMPLIANCE & INTEGRITY:
- 100% compliant with updated strict $jsonSchema validator in 028_lesson_plan_documents.js.
- BSON 32-bit int (NumberInt) for all relational IDs, period numbers, and user IDs.
- S3 object key convention:
  lessons/{school_id}/{branch_id}/{academic_year_id}/{lesson_plan_id}/{document_id}/v{version}/{filename}
- Strictly adheres to temporal constraints (Instructional dates in Oct 2026 <= 2026-10-30).
- Supported attachment types: "RESOURCE", "ATTACHMENT", "REFERENCE", "MEDIA"
- Valid lifecycle statuses: "UPLOADING", "ACTIVE", "FAILED", "DELETED", "QUARANTINED"
- Deletion audit: deleted_at: date, deleted_by: NumberInt(2)
- Storage cleanup: status: "PENDING", attempts: 0
- Purges past documents prior to insertion (clean slate).
================================================================================
*/

(function () {
    var currentDbName = (typeof db !== "undefined" && db.getName && db.getName() !== "test") ? db.getName() : "Thinkigen";
    var targetDb = typeof db !== "undefined" ? db.getSiblingDB(currentDbName) : null;
    if (!targetDb) {
        throw new Error("Unable to resolve target MongoDB database '" + currentDbName + "'.");
    }

    var COLLECTION_NAME = "lesson_plan_documents";

    print("================================================================================");
    print("SEEDING TIMETABLE PERIOD LESSON PLANS: " + COLLECTION_NAME);
    print("Target Database: " + targetDb.getName());
    print("Scope:           School 1, Branch 1, Class 1, Section 1");
    print("Timestamp:       " + new Date().toISOString());
    print("================================================================================");

    // -------------------------------------------------------------------------
    // STEP 1: Purge previous mock documents (Clean Slate)
    // -------------------------------------------------------------------------
    print("\n[1/3] Purging existing documents in " + COLLECTION_NAME + "...");
    var deleteResult = targetDb[COLLECTION_NAME].deleteMany({});
    print("      Deleted " + deleteResult.deletedCount + " previous documents.");

    // -------------------------------------------------------------------------
    // STEP 2: Define 84 Timetable Period Lesson Plan Documents
    // -------------------------------------------------------------------------
    var documents = [
        // ---------------------------------------------------------------------
        // DOC 1: Day 0 (2026-10-12) Period 1 - English (TP #1, Teacher 1)
        // Chapter: English Literature & Comprehension | Topic: Poetry and Prose
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000001"),
            document_id: "DOC-LP-2026-000001",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(1),
                timetable_period_id: NumberInt(1),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-12T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_001",
                chapter_name: "English Literature & Comprehension",
                topic_id: "eng_topic_001",
                topic_name: "Poetry and Prose"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(1)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_1_eng_poetry_prose.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "51d4827690a672c0c8e07bedbc7d4aa46927acb016772b49c3e6ff57a39fd577"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/1/DOC-LP-2026-000001/v1/lesson_plan_period_1_eng_poetry_prose.pdf",
                version_id: "s3.ver.1.1.2026.tp1.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/1/DOC-LP-2026-000001/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-12T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-12T08:30:00Z"),
            updated_at: ISODate("2026-10-12T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 2: Day 0 (2026-10-12) Period 2 - Mathematics (TP #2, Teacher 8)
        // Chapter: Number Systems & Rational Numbers | Topic: Natural and Whole Numbers
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000002"),
            document_id: "DOC-LP-2026-000002",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(2),
                timetable_period_id: NumberInt(2),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-12T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_001",
                chapter_name: "Number Systems & Rational Numbers",
                topic_id: "mat_topic_001",
                topic_name: "Natural and Whole Numbers"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(2)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_2_mat_natural_whole_numbers.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "778993badc168d67349e698fec563b8e1c433c808278c8d13b15ae2f73ed85be"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/2/DOC-LP-2026-000002/v1/lesson_plan_period_2_mat_natural_whole_numbers.pdf",
                version_id: "s3.ver.1.1.2026.tp2.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/2/DOC-LP-2026-000002/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-12T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-12T09:15:00Z"),
            updated_at: ISODate("2026-10-12T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 3: Day 0 (2026-10-12) Period 4 - Science (TP #4, Teacher 15)
        // Chapter: Living and Non-Living Things | Topic: Living Things
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000003"),
            document_id: "DOC-LP-2026-000003",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(4),
                timetable_period_id: NumberInt(4),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-12T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_001",
                chapter_name: "Living and Non-Living Things",
                topic_id: "sci_topic_001",
                topic_name: "Living Things"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(4)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_4_sci_living_things.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "63051b909c8d8c7381951ebcd0801bd348d130bb695d4718dd1f5bb375b565ad"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/4/DOC-LP-2026-000003/v1/lesson_plan_period_4_sci_living_things.pdf",
                version_id: "s3.ver.1.1.2026.tp4.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/4/DOC-LP-2026-000003/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-12T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-12T10:15:00Z"),
            updated_at: ISODate("2026-10-12T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 4: Day 0 (2026-10-12) Period 5 - Social Science (TP #5, Teacher 22)
        // Chapter: Our Society and Environment | Topic: Families and Communities
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000004"),
            document_id: "DOC-LP-2026-000004",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(5),
                timetable_period_id: NumberInt(5),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-12T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_001",
                chapter_name: "Our Society and Environment",
                topic_id: "sst_topic_001",
                topic_name: "Families and Communities"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(5)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_5_sst_families_communities.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "ed753cca6ca8c6e0094a37b847a74ab3e2a08a7b5f7489945f90451ab11df97d"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/5/DOC-LP-2026-000004/v1/lesson_plan_period_5_sst_families_communities.pdf",
                version_id: "s3.ver.1.1.2026.tp5.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/5/DOC-LP-2026-000004/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-12T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-12T11:00:00Z"),
            updated_at: ISODate("2026-10-12T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 5: Day 0 (2026-10-12) Period 7 - Computer Science (TP #7, Teacher 29)
        // Chapter: Introduction to Computers & Hardware | Topic: Computer Basics
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000005"),
            document_id: "DOC-LP-2026-000005",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(7),
                timetable_period_id: NumberInt(7),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-12T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_001",
                chapter_name: "Introduction to Computers & Hardware",
                topic_id: "csc_topic_001",
                topic_name: "Computer Basics"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(7)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_7_csc_computer_basics.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "449029b0f548c131cbd9cb78192faa4d4480db81c07ee628b2fe12f8c44faf17"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/7/DOC-LP-2026-000005/v1/lesson_plan_period_7_csc_computer_basics.pdf",
                version_id: "s3.ver.1.1.2026.tp7.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/7/DOC-LP-2026-000005/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-12T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-12T12:30:00Z"),
            updated_at: ISODate("2026-10-12T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 6: Day 0 (2026-10-12) Period 8 - Physical Education (TP #8, Teacher 35)
        // Chapter: Athletics & Sprint Training | Topic: Sprint Techniques
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000006"),
            document_id: "DOC-LP-2026-000006",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(8),
                timetable_period_id: NumberInt(8),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-12T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_001",
                chapter_name: "Athletics & Sprint Training",
                topic_id: "pe_topic_001",
                topic_name: "Sprint Techniques"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(8)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_8_pe_sprint_techniques.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "652f1e4b66bf9b56e0315ad19197b6323e1265c3d7984a01583f1f5c77d29f24"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/8/DOC-LP-2026-000006/v1/lesson_plan_period_8_pe_sprint_techniques.pdf",
                version_id: "s3.ver.1.1.2026.tp8.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/8/DOC-LP-2026-000006/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-12T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-12T13:15:00Z"),
            updated_at: ISODate("2026-10-12T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 7: Day 0 (2026-10-12) Period 10 - English (TP #10, Teacher 1)
        // Chapter: English Literature & Comprehension | Topic: Literary Devices
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000007"),
            document_id: "DOC-LP-2026-000007",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(10),
                timetable_period_id: NumberInt(10),
                teacher_id: NumberInt(1),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-12T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_001",
                chapter_name: "English Literature & Comprehension",
                topic_id: "eng_topic_002",
                topic_name: "Literary Devices"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(10)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_10_eng_literary_devices.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "f2bad5ab0c78b806116ae91aaa278563789dbc9c28060cc093c40ca90a9814d0"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/10/DOC-LP-2026-000007/v1/lesson_plan_period_10_eng_literary_devices.pdf",
                version_id: "s3.ver.1.1.2026.tp10.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/10/DOC-LP-2026-000007/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-12T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-12T14:15:00Z"),
            updated_at: ISODate("2026-10-12T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 8: Day 1 (2026-10-13) Period 1 - English (TP #11, Teacher 1)
        // Chapter: English Literature & Comprehension | Topic: Character Analysis
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000008"),
            document_id: "DOC-LP-2026-000008",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(11),
                timetable_period_id: NumberInt(11),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-13T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_001",
                chapter_name: "English Literature & Comprehension",
                topic_id: "eng_topic_003",
                topic_name: "Character Analysis"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(11)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_11_eng_character_analysis.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "c805ce714a5145b9b9966586cf1a3f160155dc1392ead59b1780b82b5f100f3f"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/11/DOC-LP-2026-000008/v1/lesson_plan_period_11_eng_character_analysis.pdf",
                version_id: "s3.ver.1.1.2026.tp11.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/11/DOC-LP-2026-000008/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-13T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-13T08:30:00Z"),
            updated_at: ISODate("2026-10-13T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 9: Day 1 (2026-10-13) Period 2 - Mathematics (TP #12, Teacher 8)
        // Chapter: Number Systems & Rational Numbers | Topic: Integers
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000009"),
            document_id: "DOC-LP-2026-000009",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(12),
                timetable_period_id: NumberInt(12),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-13T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_001",
                chapter_name: "Number Systems & Rational Numbers",
                topic_id: "mat_topic_002",
                topic_name: "Integers"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(12)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_12_mat_integers_arithmetic.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "31f98f6b4fc684bb915325cdb18e4c59f2c077c20363946a69449b6975c428d5"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/12/DOC-LP-2026-000009/v1/lesson_plan_period_12_mat_integers_arithmetic.pdf",
                version_id: "s3.ver.1.1.2026.tp12.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/12/DOC-LP-2026-000009/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-13T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-13T09:15:00Z"),
            updated_at: ISODate("2026-10-13T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 10: Day 1 (2026-10-13) Period 4 - Science (TP #14, Teacher 15)
        // Chapter: Living and Non-Living Things | Topic: Non-Living Things
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000000a"),
            document_id: "DOC-LP-2026-000010",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(14),
                timetable_period_id: NumberInt(14),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-13T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_001",
                chapter_name: "Living and Non-Living Things",
                topic_id: "sci_topic_002",
                topic_name: "Non-Living Things"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(14)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_14_sci_non_living_things.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "8ea506434d096ccd6892389820a438cefbae1a211c1834252073eb285f917f1a"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/14/DOC-LP-2026-000010/v1/lesson_plan_period_14_sci_non_living_things.pdf",
                version_id: "s3.ver.1.1.2026.tp14.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/14/DOC-LP-2026-000010/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-13T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-13T10:15:00Z"),
            updated_at: ISODate("2026-10-13T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 11: Day 1 (2026-10-13) Period 5 - Social Science (TP #15, Teacher 22)
        // Chapter: Our Society and Environment | Topic: Our Neighborhood
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000000b"),
            document_id: "DOC-LP-2026-000011",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(15),
                timetable_period_id: NumberInt(15),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-13T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_001",
                chapter_name: "Our Society and Environment",
                topic_id: "sst_topic_002",
                topic_name: "Our Neighborhood"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(15)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_15_sst_our_neighborhood.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "0177ab806349114de2f6f6cb5c6b0dc1b4d43b7d0a07f5a24d26477627583e11"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/15/DOC-LP-2026-000011/v1/lesson_plan_period_15_sst_our_neighborhood.pdf",
                version_id: "s3.ver.1.1.2026.tp15.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/15/DOC-LP-2026-000011/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-13T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-13T11:00:00Z"),
            updated_at: ISODate("2026-10-13T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 12: Day 1 (2026-10-13) Period 7 - Computer Science (TP #17, Teacher 29)
        // Chapter: Introduction to Computers & Hardware | Topic: Input and Output Devices
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000000c"),
            document_id: "DOC-LP-2026-000012",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(17),
                timetable_period_id: NumberInt(17),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-13T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_001",
                chapter_name: "Introduction to Computers & Hardware",
                topic_id: "csc_topic_002",
                topic_name: "Input and Output Devices"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(17)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_17_csc_input_output_devices.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "844079ad38baabc35f7e538c76f151c1e5ecdc5d80840318edc65ccc41e20d49"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/17/DOC-LP-2026-000012/v1/lesson_plan_period_17_csc_input_output_devices.pdf",
                version_id: "s3.ver.1.1.2026.tp17.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/17/DOC-LP-2026-000012/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-13T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-13T12:30:00Z"),
            updated_at: ISODate("2026-10-13T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 13: Day 1 (2026-10-13) Period 8 - Physical Education (TP #18, Teacher 35)
        // Chapter: Athletics & Sprint Training | Topic: Starting and Acceleration
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000000d"),
            document_id: "DOC-LP-2026-000013",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(18),
                timetable_period_id: NumberInt(18),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-13T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_001",
                chapter_name: "Athletics & Sprint Training",
                topic_id: "pe_topic_002",
                topic_name: "Starting and Acceleration"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(18)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_18_pe_starting_acceleration.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "3ff05f6cb64d0225b773dd7d7f5a6fc36f1fa7b3862dc3c602c20c44845fe023"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/18/DOC-LP-2026-000013/v1/lesson_plan_period_18_pe_starting_acceleration.pdf",
                version_id: "s3.ver.1.1.2026.tp18.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/18/DOC-LP-2026-000013/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-13T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-13T13:15:00Z"),
            updated_at: ISODate("2026-10-13T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 14: Day 1 (2026-10-13) Period 10 - English (TP #20, Teacher 1)
        // Chapter: Essay Writing & Creative Composition | Topic: Essay Structure
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000000e"),
            document_id: "DOC-LP-2026-000014",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(20),
                timetable_period_id: NumberInt(20),
                teacher_id: NumberInt(1),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-13T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_002",
                chapter_name: "Essay Writing & Creative Composition",
                topic_id: "eng_topic_004",
                topic_name: "Essay Structure"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(20)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_20_eng_essay_structure.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "a4562d0de081dc64cc9159783c93263c5d581a871cdffcf6be23ccb1faa5441f"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/20/DOC-LP-2026-000014/v1/lesson_plan_period_20_eng_essay_structure.pdf",
                version_id: "s3.ver.1.1.2026.tp20.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/20/DOC-LP-2026-000014/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-13T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-13T14:15:00Z"),
            updated_at: ISODate("2026-10-13T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 15: Day 2 (2026-10-14) Period 1 - English (TP #21, Teacher 1)
        // Chapter: Essay Writing & Creative Composition | Topic: Creative Writing
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000000f"),
            document_id: "DOC-LP-2026-000015",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(21),
                timetable_period_id: NumberInt(21),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-14T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_002",
                chapter_name: "Essay Writing & Creative Composition",
                topic_id: "eng_topic_005",
                topic_name: "Creative Writing"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(21)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_21_eng_creative_writing.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "f53d8668d8b3db885ed7f63f06069e04df4574fa7e0a640705beb52365cb81bd"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/21/DOC-LP-2026-000015/v1/lesson_plan_period_21_eng_creative_writing.pdf",
                version_id: "s3.ver.1.1.2026.tp21.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/21/DOC-LP-2026-000015/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-14T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-14T08:30:00Z"),
            updated_at: ISODate("2026-10-14T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 16: Day 2 (2026-10-14) Period 2 - Mathematics (TP #22, Teacher 8)
        // Chapter: Number Systems & Rational Numbers | Topic: Rational Numbers
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000010"),
            document_id: "DOC-LP-2026-000016",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(22),
                timetable_period_id: NumberInt(22),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-14T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_001",
                chapter_name: "Number Systems & Rational Numbers",
                topic_id: "mat_topic_003",
                topic_name: "Rational Numbers"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(22)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_22_mat_rational_numbers.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "87236a7114a6acb25141b9c9bb9c5e589eb2b381a18b8e68d9588719d7b50039"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/22/DOC-LP-2026-000016/v1/lesson_plan_period_22_mat_rational_numbers.pdf",
                version_id: "s3.ver.1.1.2026.tp22.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/22/DOC-LP-2026-000016/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-14T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-14T09:15:00Z"),
            updated_at: ISODate("2026-10-14T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 17: Day 2 (2026-10-14) Period 4 - Science (TP #24, Teacher 15)
        // Chapter: Living and Non-Living Things | Topic: Characteristics of Living Things
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000011"),
            document_id: "DOC-LP-2026-000017",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(24),
                timetable_period_id: NumberInt(24),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-14T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_001",
                chapter_name: "Living and Non-Living Things",
                topic_id: "sci_topic_003",
                topic_name: "Characteristics of Living Things"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(24)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_24_sci_living_characteristics.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "8910665a5707c2d7b482e9a330c98e047cb10c120c695ae2810ce42f0d7d9843"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/24/DOC-LP-2026-000017/v1/lesson_plan_period_24_sci_living_characteristics.pdf",
                version_id: "s3.ver.1.1.2026.tp24.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/24/DOC-LP-2026-000017/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-14T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-14T10:15:00Z"),
            updated_at: ISODate("2026-10-14T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 18: Day 2 (2026-10-14) Period 5 - Social Science (TP #25, Teacher 22)
        // Chapter: Our Society and Environment | Topic: Community Helpers
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000012"),
            document_id: "DOC-LP-2026-000018",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(25),
                timetable_period_id: NumberInt(25),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-14T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_001",
                chapter_name: "Our Society and Environment",
                topic_id: "sst_topic_003",
                topic_name: "Community Helpers"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(25)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_25_sst_community_helpers.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "dfa94ade877dad7761ec82c8c265f61690fb923bd96d21658214cde2c82273dd"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/25/DOC-LP-2026-000018/v1/lesson_plan_period_25_sst_community_helpers.pdf",
                version_id: "s3.ver.1.1.2026.tp25.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/25/DOC-LP-2026-000018/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-14T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-14T11:00:00Z"),
            updated_at: ISODate("2026-10-14T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 19: Day 2 (2026-10-14) Period 7 - Computer Science (TP #27, Teacher 29)
        // Chapter: Introduction to Computers & Hardware | Topic: Storage Devices
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000013"),
            document_id: "DOC-LP-2026-000019",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(27),
                timetable_period_id: NumberInt(27),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-14T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_001",
                chapter_name: "Introduction to Computers & Hardware",
                topic_id: "csc_topic_003",
                topic_name: "Storage Devices"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(27)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_27_csc_storage_devices.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "82a42098aa5932cfb6c9a8c3797051d61e211429ae96b50a571ffc5a95750073"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/27/DOC-LP-2026-000019/v1/lesson_plan_period_27_csc_storage_devices.pdf",
                version_id: "s3.ver.1.1.2026.tp27.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/27/DOC-LP-2026-000019/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-14T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-14T12:30:00Z"),
            updated_at: ISODate("2026-10-14T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 20: Day 2 (2026-10-14) Period 8 - Physical Education (TP #28, Teacher 35)
        // Chapter: Athletics & Sprint Training | Topic: Endurance Training
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000014"),
            document_id: "DOC-LP-2026-000020",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(28),
                timetable_period_id: NumberInt(28),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-14T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_001",
                chapter_name: "Athletics & Sprint Training",
                topic_id: "pe_topic_003",
                topic_name: "Endurance Training"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(28)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_28_pe_endurance_training.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "b8b0011ccf31b28c7625d50fb5c46ec73580c68ba2b626961e57853a7db0131d"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/28/DOC-LP-2026-000020/v1/lesson_plan_period_28_pe_endurance_training.pdf",
                version_id: "s3.ver.1.1.2026.tp28.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/28/DOC-LP-2026-000020/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-14T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-14T13:15:00Z"),
            updated_at: ISODate("2026-10-14T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 21: Day 2 (2026-10-14) Period 10 - Science (TP #30, Teacher 15)
        // Chapter: Living and Non-Living Things | Topic: Needs of Living Things
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000015"),
            document_id: "DOC-LP-2026-000021",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(30),
                timetable_period_id: NumberInt(30),
                teacher_id: NumberInt(15),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-14T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_001",
                chapter_name: "Living and Non-Living Things",
                topic_id: "sci_topic_004",
                topic_name: "Needs of Living Things"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(30)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_30_sci_living_needs.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "e88abd489b93873e7a6579f3cd7909635a3fe63410fac1c9e1f149710be81179"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/30/DOC-LP-2026-000021/v1/lesson_plan_period_30_sci_living_needs.pdf",
                version_id: "s3.ver.1.1.2026.tp30.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/30/DOC-LP-2026-000021/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-14T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-14T14:15:00Z"),
            updated_at: ISODate("2026-10-14T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 22: Day 3 (2026-10-15) Period 1 - English (TP #31, Teacher 1)
        // Chapter: Essay Writing & Creative Composition | Topic: Paragraph Development
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000016"),
            document_id: "DOC-LP-2026-000022",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(31),
                timetable_period_id: NumberInt(31),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-15T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_002",
                chapter_name: "Essay Writing & Creative Composition",
                topic_id: "eng_topic_006",
                topic_name: "Paragraph Development"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(31)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_31_eng_paragraph_dev.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "d4f97541d092bbbb70af6708f37965655d52654e0cdc0c09533f8cf5e707df8f"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/31/DOC-LP-2026-000022/v1/lesson_plan_period_31_eng_paragraph_dev.pdf",
                version_id: "s3.ver.1.1.2026.tp31.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/31/DOC-LP-2026-000022/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-15T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-15T08:30:00Z"),
            updated_at: ISODate("2026-10-15T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 23: Day 3 (2026-10-15) Period 2 - Mathematics (TP #32, Teacher 8)
        // Chapter: Linear Equations & Algebra | Topic: Algebraic Expressions
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000017"),
            document_id: "DOC-LP-2026-000023",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(32),
                timetable_period_id: NumberInt(32),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-15T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_002",
                chapter_name: "Linear Equations & Algebra",
                topic_id: "mat_topic_004",
                topic_name: "Algebraic Expressions"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(32)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_32_mat_algebraic_expressions.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "2b512783a6a4f21ef3eca3a7b424cb50600d6c90e3ead5cb0f98336a91a83b01"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/32/DOC-LP-2026-000023/v1/lesson_plan_period_32_mat_algebraic_expressions.pdf",
                version_id: "s3.ver.1.1.2026.tp32.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/32/DOC-LP-2026-000023/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-15T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-15T09:15:00Z"),
            updated_at: ISODate("2026-10-15T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 24: Day 3 (2026-10-15) Period 4 - Science (TP #34, Teacher 15)
        // Chapter: Living and Non-Living Things | Topic: Living and Non-Living Things Around Us
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000018"),
            document_id: "DOC-LP-2026-000024",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(34),
                timetable_period_id: NumberInt(34),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-15T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_001",
                chapter_name: "Living and Non-Living Things",
                topic_id: "sci_topic_005",
                topic_name: "Living and Non-Living Things Around Us"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(34)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_34_sci_surrounding_organisms.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "cd9e7db2be6094251fbad06e3e1e5a263a466d981fedb2f01020b28d234eea33"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/34/DOC-LP-2026-000024/v1/lesson_plan_period_34_sci_surrounding_organisms.pdf",
                version_id: "s3.ver.1.1.2026.tp34.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/34/DOC-LP-2026-000024/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-15T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-15T10:15:00Z"),
            updated_at: ISODate("2026-10-15T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 25: Day 3 (2026-10-15) Period 5 - Social Science (TP #35, Teacher 22)
        // Chapter: Medieval India & Heritage | Topic: Historical Monuments
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000019"),
            document_id: "DOC-LP-2026-000025",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(35),
                timetable_period_id: NumberInt(35),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-15T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_002",
                chapter_name: "Medieval India & Heritage",
                topic_id: "sst_topic_004",
                topic_name: "Historical Monuments"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(35)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_35_sst_historical_monuments.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "cc19b936769ccdf883beeb6873980e335e05046b3531a383f1d8659ed4d6803f"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/35/DOC-LP-2026-000025/v1/lesson_plan_period_35_sst_historical_monuments.pdf",
                version_id: "s3.ver.1.1.2026.tp35.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/35/DOC-LP-2026-000025/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-15T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-15T11:00:00Z"),
            updated_at: ISODate("2026-10-15T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 26: Day 3 (2026-10-15) Period 7 - Computer Science (TP #37, Teacher 29)
        // Chapter: Spreadsheets & Data Basics | Topic: Introduction to Spreadsheets
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000001a"),
            document_id: "DOC-LP-2026-000026",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(37),
                timetable_period_id: NumberInt(37),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-15T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_002",
                chapter_name: "Spreadsheets & Data Basics",
                topic_id: "csc_topic_004",
                topic_name: "Introduction to Spreadsheets"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(37)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_37_csc_spreadsheets_intro.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "216d4094fa0a03fb72b2f7d4c1872e6b4e5e3446fc659f76e0635c04cfc99553"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/37/DOC-LP-2026-000026/v1/lesson_plan_period_37_csc_spreadsheets_intro.pdf",
                version_id: "s3.ver.1.1.2026.tp37.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/37/DOC-LP-2026-000026/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-15T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-15T12:30:00Z"),
            updated_at: ISODate("2026-10-15T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 27: Day 3 (2026-10-15) Period 8 - Physical Education (TP #38, Teacher 35)
        // Chapter: Badminton & Racket Sports | Topic: Racket Grip and Stance
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000001b"),
            document_id: "DOC-LP-2026-000027",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(38),
                timetable_period_id: NumberInt(38),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-15T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_002",
                chapter_name: "Badminton & Racket Sports",
                topic_id: "pe_topic_004",
                topic_name: "Racket Grip and Stance"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(38)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_38_pe_racket_grip.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "fea2282bfd9609617b956d53904dd74ab8e9a0ad2a9567ab7d73bd045a115d05"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/38/DOC-LP-2026-000027/v1/lesson_plan_period_38_pe_racket_grip.pdf",
                version_id: "s3.ver.1.1.2026.tp38.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/38/DOC-LP-2026-000027/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-15T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-15T13:15:00Z"),
            updated_at: ISODate("2026-10-15T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 28: Day 3 (2026-10-15) Period 10 - English (TP #40, Teacher 1)
        // Chapter: Grammar: Tenses, Active & Passive Voice | Topic: Present, Past and Future Tenses
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000001c"),
            document_id: "DOC-LP-2026-000028",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(40),
                timetable_period_id: NumberInt(40),
                teacher_id: NumberInt(1),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-15T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_003",
                chapter_name: "Grammar: Tenses, Active & Passive Voice",
                topic_id: "eng_topic_007",
                topic_name: "Present, Past and Future Tenses"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(40)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_40_eng_verb_tenses.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "1f77758dc820ad7cedc447643d55ecda228fe467d5ef41d5273738c5e6550ae1"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/40/DOC-LP-2026-000028/v1/lesson_plan_period_40_eng_verb_tenses.pdf",
                version_id: "s3.ver.1.1.2026.tp40.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/40/DOC-LP-2026-000028/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-15T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-15T14:15:00Z"),
            updated_at: ISODate("2026-10-15T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 29: Day 4 (2026-10-16) Period 1 - English (TP #41, Teacher 1)
        // Chapter: Grammar: Tenses, Active & Passive Voice | Topic: Active Voice
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000001d"),
            document_id: "DOC-LP-2026-000029",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(41),
                timetable_period_id: NumberInt(41),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-16T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_003",
                chapter_name: "Grammar: Tenses, Active & Passive Voice",
                topic_id: "eng_topic_008",
                topic_name: "Active Voice"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(41)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_41_eng_active_voice.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "5a611f2504832d348ac00e8e94ee1efd96ff082f33f90954a0fae47b39dad9b4"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/41/DOC-LP-2026-000029/v1/lesson_plan_period_41_eng_active_voice.pdf",
                version_id: "s3.ver.1.1.2026.tp41.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/41/DOC-LP-2026-000029/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-16T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-16T08:30:00Z"),
            updated_at: ISODate("2026-10-16T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 30: Day 4 (2026-10-16) Period 2 - Mathematics (TP #42, Teacher 8)
        // Chapter: Linear Equations & Algebra | Topic: Linear Equations in One Variable
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000001e"),
            document_id: "DOC-LP-2026-000030",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(42),
                timetable_period_id: NumberInt(42),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-16T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_002",
                chapter_name: "Linear Equations & Algebra",
                topic_id: "mat_topic_005",
                topic_name: "Linear Equations in One Variable"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(42)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_42_mat_linear_equations.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "6960297a31ec8258dcf873561271a5f57ec18dfd5553c527d56e4ef7bafe0aa2"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/42/DOC-LP-2026-000030/v1/lesson_plan_period_42_mat_linear_equations.pdf",
                version_id: "s3.ver.1.1.2026.tp42.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/42/DOC-LP-2026-000030/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-16T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-16T09:15:00Z"),
            updated_at: ISODate("2026-10-16T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 31: Day 4 (2026-10-16) Period 4 - Science (TP #44, Teacher 15)
        // Chapter: Plant Life and Structures | Topic: Parts of a Plant
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000001f"),
            document_id: "DOC-LP-2026-000031",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(44),
                timetable_period_id: NumberInt(44),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-16T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_002",
                chapter_name: "Plant Life and Structures",
                topic_id: "sci_topic_006",
                topic_name: "Parts of a Plant"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(44)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_44_sci_plant_parts.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "009346c2960c234303c052e462aa7f11b6b7ff329cef465e44853dde29af0273"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/44/DOC-LP-2026-000031/v1/lesson_plan_period_44_sci_plant_parts.pdf",
                version_id: "s3.ver.1.1.2026.tp44.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/44/DOC-LP-2026-000031/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-16T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-16T10:15:00Z"),
            updated_at: ISODate("2026-10-16T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 32: Day 4 (2026-10-16) Period 5 - Social Science (TP #45, Teacher 22)
        // Chapter: Medieval India & Heritage | Topic: Indian Traditions and Festivals
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000020"),
            document_id: "DOC-LP-2026-000032",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(45),
                timetable_period_id: NumberInt(45),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-16T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_002",
                chapter_name: "Medieval India & Heritage",
                topic_id: "sst_topic_005",
                topic_name: "Indian Traditions and Festivals"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(45)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_45_sst_indian_traditions.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "9c64ca2fde87eb625572e00e1db5fbc8684455cdd218567f6c4ece5f07934a7b"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/45/DOC-LP-2026-000032/v1/lesson_plan_period_45_sst_indian_traditions.pdf",
                version_id: "s3.ver.1.1.2026.tp45.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/45/DOC-LP-2026-000032/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-16T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-16T11:00:00Z"),
            updated_at: ISODate("2026-10-16T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 33: Day 4 (2026-10-16) Period 7 - Computer Science (TP #47, Teacher 29)
        // Chapter: Spreadsheets & Data Basics | Topic: SQL SELECT Queries
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000021"),
            document_id: "DOC-LP-2026-000033",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(47),
                timetable_period_id: NumberInt(47),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-16T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_002",
                chapter_name: "Spreadsheets & Data Basics",
                topic_id: "csc_topic_005",
                topic_name: "SQL SELECT Queries"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(47)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_47_csc_sql_queries.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "0050878537d210a24d21339a9b75aa77cdb5422678cefc0aff051b46ab0644ba"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/47/DOC-LP-2026-000033/v1/lesson_plan_period_47_csc_sql_queries.pdf",
                version_id: "s3.ver.1.1.2026.tp47.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/47/DOC-LP-2026-000033/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-16T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-16T12:30:00Z"),
            updated_at: ISODate("2026-10-16T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 34: Day 4 (2026-10-16) Period 8 - Physical Education (TP #48, Teacher 35)
        // Chapter: Badminton & Racket Sports | Topic: Serving Techniques
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000022"),
            document_id: "DOC-LP-2026-000034",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(48),
                timetable_period_id: NumberInt(48),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-16T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_002",
                chapter_name: "Badminton & Racket Sports",
                topic_id: "pe_topic_005",
                topic_name: "Serving Techniques"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(48)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_48_pe_serving_techniques.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "0d1bb09f1555a3e983f6b383e230f61e219713f6bfeb2fe989defc554e0224bb"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/48/DOC-LP-2026-000034/v1/lesson_plan_period_48_pe_serving_techniques.pdf",
                version_id: "s3.ver.1.1.2026.tp48.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/48/DOC-LP-2026-000034/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-16T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-16T13:15:00Z"),
            updated_at: ISODate("2026-10-16T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 35: Day 4 (2026-10-16) Period 10 - English (TP #50, Teacher 1)
        // Chapter: Grammar: Tenses, Active & Passive Voice | Topic: Passive Voice
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000023"),
            document_id: "DOC-LP-2026-000035",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(50),
                timetable_period_id: NumberInt(50),
                teacher_id: NumberInt(1),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-16T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_003",
                chapter_name: "Grammar: Tenses, Active & Passive Voice",
                topic_id: "eng_topic_009",
                topic_name: "Passive Voice"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(50)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_50_eng_passive_voice.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "c5630ead318ac49cb5dba5d27b48e8d269ab53d7d1601fd714b4ac34e75b1dfc"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/50/DOC-LP-2026-000035/v1/lesson_plan_period_50_eng_passive_voice.pdf",
                version_id: "s3.ver.1.1.2026.tp50.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/50/DOC-LP-2026-000035/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-16T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-16T14:15:00Z"),
            updated_at: ISODate("2026-10-16T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 36: Day 5 (2026-10-17) Period 1 - English (TP #51, Teacher 1)
        // Chapter: English Literature & Comprehension | Topic: Poetry and Prose
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000024"),
            document_id: "DOC-LP-2026-000036",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(51),
                timetable_period_id: NumberInt(51),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-17T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_001",
                chapter_name: "English Literature & Comprehension",
                topic_id: "eng_topic_001",
                topic_name: "Poetry and Prose"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(51)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_51_eng_poetry_prose.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "893c984dbce13944d79ed897bbf2370454b884e34f3f7439c44d70db864cf9a7"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/51/DOC-LP-2026-000036/v1/lesson_plan_period_51_eng_poetry_prose.pdf",
                version_id: "s3.ver.1.1.2026.tp51.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/51/DOC-LP-2026-000036/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-17T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-17T08:30:00Z"),
            updated_at: ISODate("2026-10-17T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 37: Day 5 (2026-10-17) Period 2 - Mathematics (TP #52, Teacher 8)
        // Chapter: Linear Equations & Algebra | Topic: Solving Linear Equations
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000025"),
            document_id: "DOC-LP-2026-000037",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(52),
                timetable_period_id: NumberInt(52),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-17T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_002",
                chapter_name: "Linear Equations & Algebra",
                topic_id: "mat_topic_006",
                topic_name: "Solving Linear Equations"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(52)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_52_mat_solving_equations.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "ac68e6ec4892a48ca618a9fbf06ec70b32c95bd1d3ec00250de6188533c44817"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/52/DOC-LP-2026-000037/v1/lesson_plan_period_52_mat_solving_equations.pdf",
                version_id: "s3.ver.1.1.2026.tp52.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/52/DOC-LP-2026-000037/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-17T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-17T09:15:00Z"),
            updated_at: ISODate("2026-10-17T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 38: Day 5 (2026-10-17) Period 4 - Science (TP #54, Teacher 15)
        // Chapter: Plant Life and Structures | Topic: Roots
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000026"),
            document_id: "DOC-LP-2026-000038",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(54),
                timetable_period_id: NumberInt(54),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-17T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_002",
                chapter_name: "Plant Life and Structures",
                topic_id: "sci_topic_007",
                topic_name: "Roots"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(54)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_54_sci_plant_roots.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "bb3bec01dabfa90e492fee76beedf36de45ffef308b5aa1793da674a27c4f9a0"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/54/DOC-LP-2026-000038/v1/lesson_plan_period_54_sci_plant_roots.pdf",
                version_id: "s3.ver.1.1.2026.tp54.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/54/DOC-LP-2026-000038/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-17T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-17T10:15:00Z"),
            updated_at: ISODate("2026-10-17T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 39: Day 5 (2026-10-17) Period 5 - Social Science (TP #55, Teacher 22)
        // Chapter: Medieval India & Heritage | Topic: National Symbols
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000027"),
            document_id: "DOC-LP-2026-000039",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(55),
                timetable_period_id: NumberInt(55),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-17T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_002",
                chapter_name: "Medieval India & Heritage",
                topic_id: "sst_topic_006",
                topic_name: "National Symbols"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(55)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_55_sst_national_symbols.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "cdca5a064f8cebf8fd9a674a50a4a8584707ad229a07d188494b22382f06664f"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/55/DOC-LP-2026-000039/v1/lesson_plan_period_55_sst_national_symbols.pdf",
                version_id: "s3.ver.1.1.2026.tp55.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/55/DOC-LP-2026-000039/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-17T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-17T11:00:00Z"),
            updated_at: ISODate("2026-10-17T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 40: Day 5 (2026-10-17) Period 7 - Computer Science (TP #57, Teacher 29)
        // Chapter: Spreadsheets & Data Basics | Topic: Filtering and Sorting Data
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000028"),
            document_id: "DOC-LP-2026-000040",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(57),
                timetable_period_id: NumberInt(57),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-17T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_002",
                chapter_name: "Spreadsheets & Data Basics",
                topic_id: "csc_topic_006",
                topic_name: "Filtering and Sorting Data"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(57)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_57_csc_filtering_sorting.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "cfdcea9265a4c33b3e944a360d76e546045e899ff74ea7f735ac00e5bc2fea9e"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/57/DOC-LP-2026-000040/v1/lesson_plan_period_57_csc_filtering_sorting.pdf",
                version_id: "s3.ver.1.1.2026.tp57.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/57/DOC-LP-2026-000040/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-17T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-17T12:30:00Z"),
            updated_at: ISODate("2026-10-17T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 41: Day 5 (2026-10-17) Period 8 - Physical Education (TP #58, Teacher 35)
        // Chapter: Badminton & Racket Sports | Topic: Footwork and Court Movement
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000029"),
            document_id: "DOC-LP-2026-000041",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(58),
                timetable_period_id: NumberInt(58),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-17T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_002",
                chapter_name: "Badminton & Racket Sports",
                topic_id: "pe_topic_006",
                topic_name: "Footwork and Court Movement"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(58)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_58_pe_footwork_movement.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "96c513759c28230df8a2d81c8c77c45dba5883290d23ecbb8dd88d30f1ceb607"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/58/DOC-LP-2026-000041/v1/lesson_plan_period_58_pe_footwork_movement.pdf",
                version_id: "s3.ver.1.1.2026.tp58.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/58/DOC-LP-2026-000041/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-17T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-17T13:15:00Z"),
            updated_at: ISODate("2026-10-17T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 42: Day 5 (2026-10-17) Period 10 - Science (TP #60, Teacher 15)
        // Chapter: Plant Life and Structures | Topic: Stem
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000002a"),
            document_id: "DOC-LP-2026-000042",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(60),
                timetable_period_id: NumberInt(60),
                teacher_id: NumberInt(15),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-17T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_002",
                chapter_name: "Plant Life and Structures",
                topic_id: "sci_topic_008",
                topic_name: "Stem"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(60)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_60_sci_plant_stem.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "39d8174057663e0863ed574564f15bd14ceb1eced8197574fc46a8441e731706"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/60/DOC-LP-2026-000042/v1/lesson_plan_period_60_sci_plant_stem.pdf",
                version_id: "s3.ver.1.1.2026.tp60.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/60/DOC-LP-2026-000042/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-17T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-17T14:15:00Z"),
            updated_at: ISODate("2026-10-17T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 43: Day 6 (2026-10-19) Period 1 - English (TP #61, Teacher 1)
        // Chapter: English Literature & Comprehension | Topic: Literary Devices
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000002b"),
            document_id: "DOC-LP-2026-000043",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(61),
                timetable_period_id: NumberInt(61),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-19T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_001",
                chapter_name: "English Literature & Comprehension",
                topic_id: "eng_topic_002",
                topic_name: "Literary Devices"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(61)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_61_eng_literary_devices.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "698ab35451a9281fa6aea2fe727539ebe7f68ff0f94aaea2822504c8b4aed98c"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/61/DOC-LP-2026-000043/v1/lesson_plan_period_61_eng_literary_devices.pdf",
                version_id: "s3.ver.1.1.2026.tp61.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/61/DOC-LP-2026-000043/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-19T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-19T08:30:00Z"),
            updated_at: ISODate("2026-10-19T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 44: Day 6 (2026-10-19) Period 2 - Mathematics (TP #62, Teacher 8)
        // Chapter: Geometry: Triangles & Constructions | Topic: Types of Triangles
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000002c"),
            document_id: "DOC-LP-2026-000044",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(62),
                timetable_period_id: NumberInt(62),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-19T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_003",
                chapter_name: "Geometry: Triangles & Constructions",
                topic_id: "mat_topic_007",
                topic_name: "Types of Triangles"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(62)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_62_mat_triangle_types.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "67c5994db27e2e38662c1f64deeb88d8107332404cc6760182994a7908ed0d7f"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/62/DOC-LP-2026-000044/v1/lesson_plan_period_62_mat_triangle_types.pdf",
                version_id: "s3.ver.1.1.2026.tp62.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/62/DOC-LP-2026-000044/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-19T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-19T09:15:00Z"),
            updated_at: ISODate("2026-10-19T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 45: Day 6 (2026-10-19) Period 4 - Science (TP #64, Teacher 15)
        // Chapter: Plant Life and Structures | Topic: Leaves
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000002d"),
            document_id: "DOC-LP-2026-000045",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(64),
                timetable_period_id: NumberInt(64),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-19T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_002",
                chapter_name: "Plant Life and Structures",
                topic_id: "sci_topic_009",
                topic_name: "Leaves"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(64)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_64_sci_plant_leaves.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "d3f26b2187f11788d99a8bebbf20d3aff53f7951cd473ee8dd1f175b3c718c59"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/64/DOC-LP-2026-000045/v1/lesson_plan_period_64_sci_plant_leaves.pdf",
                version_id: "s3.ver.1.1.2026.tp64.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/64/DOC-LP-2026-000045/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-19T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-19T10:15:00Z"),
            updated_at: ISODate("2026-10-19T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 46: Day 6 (2026-10-19) Period 5 - Social Science (TP #65, Teacher 22)
        // Chapter: Natural Resources & Conservation | Topic: Land and Water Resources
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000002e"),
            document_id: "DOC-LP-2026-000046",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(65),
                timetable_period_id: NumberInt(65),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-19T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_003",
                chapter_name: "Natural Resources & Conservation",
                topic_id: "sst_topic_007",
                topic_name: "Land and Water Resources"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(65)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_65_sst_land_water_resources.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "c0e04664563fa6ac3abd5cbabfa9ed319d74b0949b63cb6d435df8e9f2731fe1"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/65/DOC-LP-2026-000046/v1/lesson_plan_period_65_sst_land_water_resources.pdf",
                version_id: "s3.ver.1.1.2026.tp65.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/65/DOC-LP-2026-000046/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-19T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-19T11:00:00Z"),
            updated_at: ISODate("2026-10-19T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 47: Day 6 (2026-10-19) Period 7 - Computer Science (TP #67, Teacher 29)
        // Chapter: Cybersecurity & Digital Safety | Topic: Online Safety
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000002f"),
            document_id: "DOC-LP-2026-000047",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(67),
                timetable_period_id: NumberInt(67),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-19T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_003",
                chapter_name: "Cybersecurity & Digital Safety",
                topic_id: "csc_topic_007",
                topic_name: "Online Safety"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(67)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_67_csc_online_safety.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "ba583ebb6e8c4b5d0b2b2025376899f94b96a1ef8e97ed6dc4a567a8e86e6f45"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/67/DOC-LP-2026-000047/v1/lesson_plan_period_67_csc_online_safety.pdf",
                version_id: "s3.ver.1.1.2026.tp67.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/67/DOC-LP-2026-000047/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-19T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-19T12:30:00Z"),
            updated_at: ISODate("2026-10-19T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 48: Day 6 (2026-10-19) Period 8 - Physical Education (TP #68, Teacher 35)
        // Chapter: Yoga & Flexibility Training | Topic: Basic Yoga Postures
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000030"),
            document_id: "DOC-LP-2026-000048",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(68),
                timetable_period_id: NumberInt(68),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-19T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_003",
                chapter_name: "Yoga & Flexibility Training",
                topic_id: "pe_topic_007",
                topic_name: "Basic Yoga Postures"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(68)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_68_pe_yoga_postures.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "59d99ec4e9d8fe8a664f53386181e4baa21c93f46b7dc735424f0e5f80292736"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/68/DOC-LP-2026-000048/v1/lesson_plan_period_68_pe_yoga_postures.pdf",
                version_id: "s3.ver.1.1.2026.tp68.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/68/DOC-LP-2026-000048/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-19T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-19T13:15:00Z"),
            updated_at: ISODate("2026-10-19T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 49: Day 6 (2026-10-19) Period 10 - English (TP #70, Teacher 1)
        // Chapter: English Literature & Comprehension | Topic: Character Analysis
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000031"),
            document_id: "DOC-LP-2026-000049",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(70),
                timetable_period_id: NumberInt(70),
                teacher_id: NumberInt(1),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-19T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_001",
                chapter_name: "English Literature & Comprehension",
                topic_id: "eng_topic_003",
                topic_name: "Character Analysis"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(70)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_70_eng_character_analysis.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "82da140d70369379358a19497b3ee6ed1278da367133def182a5379813b20d43"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/70/DOC-LP-2026-000049/v1/lesson_plan_period_70_eng_character_analysis.pdf",
                version_id: "s3.ver.1.1.2026.tp70.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/70/DOC-LP-2026-000049/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-19T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-19T14:15:00Z"),
            updated_at: ISODate("2026-10-19T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 50: Day 7 (2026-10-20) Period 1 - English (TP #71, Teacher 1)
        // Chapter: Essay Writing & Creative Composition | Topic: Essay Structure
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000032"),
            document_id: "DOC-LP-2026-000050",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(71),
                timetable_period_id: NumberInt(71),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-20T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_002",
                chapter_name: "Essay Writing & Creative Composition",
                topic_id: "eng_topic_004",
                topic_name: "Essay Structure"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(71)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_71_eng_essay_structure.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "79cff4e822615a14f05b0baf5d75e99b178193951027be84ae496575c961eca2"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/71/DOC-LP-2026-000050/v1/lesson_plan_period_71_eng_essay_structure.pdf",
                version_id: "s3.ver.1.1.2026.tp71.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/71/DOC-LP-2026-000050/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-20T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-20T08:30:00Z"),
            updated_at: ISODate("2026-10-20T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 51: Day 7 (2026-10-20) Period 2 - Mathematics (TP #72, Teacher 8)
        // Chapter: Geometry: Triangles & Constructions | Topic: Triangle Properties
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000033"),
            document_id: "DOC-LP-2026-000051",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(72),
                timetable_period_id: NumberInt(72),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-20T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_003",
                chapter_name: "Geometry: Triangles & Constructions",
                topic_id: "mat_topic_008",
                topic_name: "Triangle Properties"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(72)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_72_mat_triangle_properties.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "3f08551d7544f5817e1e2e511b34a38ffb03612232aad0d23920f85d9b0288b7"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/72/DOC-LP-2026-000051/v1/lesson_plan_period_72_mat_triangle_properties.pdf",
                version_id: "s3.ver.1.1.2026.tp72.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/72/DOC-LP-2026-000051/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-20T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-20T09:15:00Z"),
            updated_at: ISODate("2026-10-20T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 52: Day 7 (2026-10-20) Period 4 - Science (TP #74, Teacher 15)
        // Chapter: Plant Life and Structures | Topic: Flowers, Fruits and Seeds
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000034"),
            document_id: "DOC-LP-2026-000052",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(74),
                timetable_period_id: NumberInt(74),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-20T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_002",
                chapter_name: "Plant Life and Structures",
                topic_id: "sci_topic_010",
                topic_name: "Flowers, Fruits and Seeds"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(74)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_74_sci_flowers_fruits_seeds.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "be89a5b08083df234726c42ab711d7932c2919efd10e1e73747545331b8dca7e"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/74/DOC-LP-2026-000052/v1/lesson_plan_period_74_sci_flowers_fruits_seeds.pdf",
                version_id: "s3.ver.1.1.2026.tp74.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/74/DOC-LP-2026-000052/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-20T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-20T10:15:00Z"),
            updated_at: ISODate("2026-10-20T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 53: Day 7 (2026-10-20) Period 5 - Social Science (TP #75, Teacher 22)
        // Chapter: Natural Resources & Conservation | Topic: Forest and Wildlife
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000035"),
            document_id: "DOC-LP-2026-000053",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(75),
                timetable_period_id: NumberInt(75),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-20T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_003",
                chapter_name: "Natural Resources & Conservation",
                topic_id: "sst_topic_008",
                topic_name: "Forest and Wildlife"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(75)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_75_sst_forest_wildlife.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "b3e790459a0922cebcd9a04169488e8db7a702cf4745c9afff76c5ee9afd513e"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/75/DOC-LP-2026-000053/v1/lesson_plan_period_75_sst_forest_wildlife.pdf",
                version_id: "s3.ver.1.1.2026.tp75.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/75/DOC-LP-2026-000053/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-20T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-20T11:00:00Z"),
            updated_at: ISODate("2026-10-20T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 54: Day 7 (2026-10-20) Period 7 - Computer Science (TP #77, Teacher 29)
        // Chapter: Cybersecurity & Digital Safety | Topic: Passwords and Authentication
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000036"),
            document_id: "DOC-LP-2026-000054",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(77),
                timetable_period_id: NumberInt(77),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-20T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_003",
                chapter_name: "Cybersecurity & Digital Safety",
                topic_id: "csc_topic_008",
                topic_name: "Passwords and Authentication"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(77)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_77_csc_passwords_auth.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "ceb6b7262f27d8c2540e3141ea8aed7a7ee69228974d0821d102c25c9c2d1f35"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/77/DOC-LP-2026-000054/v1/lesson_plan_period_77_csc_passwords_auth.pdf",
                version_id: "s3.ver.1.1.2026.tp77.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/77/DOC-LP-2026-000054/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-20T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-20T12:30:00Z"),
            updated_at: ISODate("2026-10-20T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 55: Day 7 (2026-10-20) Period 8 - Physical Education (TP #78, Teacher 35)
        // Chapter: Yoga & Flexibility Training | Topic: Breathing Techniques
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000037"),
            document_id: "DOC-LP-2026-000055",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(78),
                timetable_period_id: NumberInt(78),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-20T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_003",
                chapter_name: "Yoga & Flexibility Training",
                topic_id: "pe_topic_008",
                topic_name: "Breathing Techniques"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(78)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_78_pe_pranayama_breathing.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "df02d088b93b666c045a7cad7cfd686e35681bab4c76c4bdb821adfd6c00c391"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/78/DOC-LP-2026-000055/v1/lesson_plan_period_78_pe_pranayama_breathing.pdf",
                version_id: "s3.ver.1.1.2026.tp78.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/78/DOC-LP-2026-000055/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-20T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-20T13:15:00Z"),
            updated_at: ISODate("2026-10-20T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 56: Day 7 (2026-10-20) Period 10 - English (TP #80, Teacher 1)
        // Chapter: Essay Writing & Creative Composition | Topic: Creative Writing
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000038"),
            document_id: "DOC-LP-2026-000056",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(80),
                timetable_period_id: NumberInt(80),
                teacher_id: NumberInt(1),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-20T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_002",
                chapter_name: "Essay Writing & Creative Composition",
                topic_id: "eng_topic_005",
                topic_name: "Creative Writing"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(80)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_80_eng_creative_writing.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "7977bf1505da638c9728d387da91e1305afe12234147212bed003e8efe27c65b"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/80/DOC-LP-2026-000056/v1/lesson_plan_period_80_eng_creative_writing.pdf",
                version_id: "s3.ver.1.1.2026.tp80.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/80/DOC-LP-2026-000056/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-20T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-20T14:15:00Z"),
            updated_at: ISODate("2026-10-20T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 57: Day 8 (2026-10-21) Period 1 - English (TP #81, Teacher 1)
        // Chapter: Essay Writing & Creative Composition | Topic: Paragraph Development
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000039"),
            document_id: "DOC-LP-2026-000057",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(81),
                timetable_period_id: NumberInt(81),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-21T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_002",
                chapter_name: "Essay Writing & Creative Composition",
                topic_id: "eng_topic_006",
                topic_name: "Paragraph Development"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(81)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_81_eng_paragraph_dev.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "3ee666b38d1f9a4b9847926a730137bdf8cf80aae232b76d6cf8f1870b4ccdb3"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/81/DOC-LP-2026-000057/v1/lesson_plan_period_81_eng_paragraph_dev.pdf",
                version_id: "s3.ver.1.1.2026.tp81.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/81/DOC-LP-2026-000057/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-21T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-21T08:30:00Z"),
            updated_at: ISODate("2026-10-21T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 58: Day 8 (2026-10-21) Period 2 - Mathematics (TP #82, Teacher 8)
        // Chapter: Geometry: Triangles & Constructions | Topic: Geometric Constructions
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000003a"),
            document_id: "DOC-LP-2026-000058",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(82),
                timetable_period_id: NumberInt(82),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-21T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_003",
                chapter_name: "Geometry: Triangles & Constructions",
                topic_id: "mat_topic_009",
                topic_name: "Geometric Constructions"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(82)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_82_mat_geometric_constructions.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "3a6b53cd595357181c6cb77d098e5afa8c92c1d140aaaf563ea37090599d22b3"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/82/DOC-LP-2026-000058/v1/lesson_plan_period_82_mat_geometric_constructions.pdf",
                version_id: "s3.ver.1.1.2026.tp82.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/82/DOC-LP-2026-000058/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-21T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-21T09:15:00Z"),
            updated_at: ISODate("2026-10-21T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 59: Day 8 (2026-10-21) Period 4 - Science (TP #84, Teacher 15)
        // Chapter: Our Environment and Surroundings | Topic: Our Surroundings
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000003b"),
            document_id: "DOC-LP-2026-000059",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(84),
                timetable_period_id: NumberInt(84),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-21T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_003",
                chapter_name: "Our Environment and Surroundings",
                topic_id: "sci_topic_011",
                topic_name: "Our Surroundings"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(84)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_84_sci_our_surroundings.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "863d227704401542e59acf4fdfd996a0040c95e7127c012e1a7fac097dbe2eab"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/84/DOC-LP-2026-000059/v1/lesson_plan_period_84_sci_our_surroundings.pdf",
                version_id: "s3.ver.1.1.2026.tp84.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/84/DOC-LP-2026-000059/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-21T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-21T10:15:00Z"),
            updated_at: ISODate("2026-10-21T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 60: Day 8 (2026-10-21) Period 5 - Social Science (TP #85, Teacher 22)
        // Chapter: Natural Resources & Conservation | Topic: Environmental Conservation
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000003c"),
            document_id: "DOC-LP-2026-000060",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(85),
                timetable_period_id: NumberInt(85),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-21T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_003",
                chapter_name: "Natural Resources & Conservation",
                topic_id: "sst_topic_009",
                topic_name: "Environmental Conservation"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(85)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_85_sst_conservation_practices.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "6ec3b48b26b9a77b0cd7aabd2eadf0d291be6a5af38f1d0ffb11acc8532744be"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/85/DOC-LP-2026-000060/v1/lesson_plan_period_85_sst_conservation_practices.pdf",
                version_id: "s3.ver.1.1.2026.tp85.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/85/DOC-LP-2026-000060/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-21T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-21T11:00:00Z"),
            updated_at: ISODate("2026-10-21T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 61: Day 8 (2026-10-21) Period 7 - Computer Science (TP #87, Teacher 29)
        // Chapter: Cybersecurity & Digital Safety | Topic: Recognizing Online Threats
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000003d"),
            document_id: "DOC-LP-2026-000061",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(87),
                timetable_period_id: NumberInt(87),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-21T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_003",
                chapter_name: "Cybersecurity & Digital Safety",
                topic_id: "csc_topic_009",
                topic_name: "Recognizing Online Threats"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(87)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_87_csc_online_threats.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "f948b310861fe1ff941a4a6b3b8c936e042ce56ef3bfcdd05fa79ac6c4c45504"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/87/DOC-LP-2026-000061/v1/lesson_plan_period_87_csc_online_threats.pdf",
                version_id: "s3.ver.1.1.2026.tp87.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/87/DOC-LP-2026-000061/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-21T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-21T12:30:00Z"),
            updated_at: ISODate("2026-10-21T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 62: Day 8 (2026-10-21) Period 8 - Physical Education (TP #88, Teacher 35)
        // Chapter: Yoga & Flexibility Training | Topic: Flexibility Exercises
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000003e"),
            document_id: "DOC-LP-2026-000062",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(88),
                timetable_period_id: NumberInt(88),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-21T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_003",
                chapter_name: "Yoga & Flexibility Training",
                topic_id: "pe_topic_009",
                topic_name: "Flexibility Exercises"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(88)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_88_pe_flexibility_drills.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "e54605f1b3c15d6dbb212480e53a7e62150a06416810ee47041c01d5c4f5bf6e"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/88/DOC-LP-2026-000062/v1/lesson_plan_period_88_pe_flexibility_drills.pdf",
                version_id: "s3.ver.1.1.2026.tp88.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/88/DOC-LP-2026-000062/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-21T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-21T13:15:00Z"),
            updated_at: ISODate("2026-10-21T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 63: Day 8 (2026-10-21) Period 10 - Science (TP #90, Teacher 15)
        // Chapter: Our Environment and Surroundings | Topic: Air Around Us
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000003f"),
            document_id: "DOC-LP-2026-000063",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(90),
                timetable_period_id: NumberInt(90),
                teacher_id: NumberInt(15),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-21T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_003",
                chapter_name: "Our Environment and Surroundings",
                topic_id: "sci_topic_012",
                topic_name: "Air Around Us"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(90)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_90_sci_air_around_us.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "7ce9832cf636a3109c54af6cd4b71b052f23b5b1cda27345005186ef00f3da9b"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/90/DOC-LP-2026-000063/v1/lesson_plan_period_90_sci_air_around_us.pdf",
                version_id: "s3.ver.1.1.2026.tp90.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/90/DOC-LP-2026-000063/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-21T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-21T14:15:00Z"),
            updated_at: ISODate("2026-10-21T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 64: Day 9 (2026-10-22) Period 1 - English (TP #91, Teacher 1)
        // Chapter: Grammar: Tenses, Active & Passive Voice | Topic: Present, Past and Future Tenses
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000040"),
            document_id: "DOC-LP-2026-000064",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(91),
                timetable_period_id: NumberInt(91),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-22T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_003",
                chapter_name: "Grammar: Tenses, Active & Passive Voice",
                topic_id: "eng_topic_007",
                topic_name: "Present, Past and Future Tenses"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(91)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_91_eng_verb_tenses.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "7d7594a61d993d36ea94fe51e400378c2445e776898e68417f603a36a36c957b"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/91/DOC-LP-2026-000064/v1/lesson_plan_period_91_eng_verb_tenses.pdf",
                version_id: "s3.ver.1.1.2026.tp91.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/91/DOC-LP-2026-000064/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-22T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-22T08:30:00Z"),
            updated_at: ISODate("2026-10-22T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 65: Day 9 (2026-10-22) Period 2 - Mathematics (TP #92, Teacher 8)
        // Chapter: Number Systems & Rational Numbers | Topic: Natural and Whole Numbers
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000041"),
            document_id: "DOC-LP-2026-000065",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(92),
                timetable_period_id: NumberInt(92),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-22T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_001",
                chapter_name: "Number Systems & Rational Numbers",
                topic_id: "mat_topic_001",
                topic_name: "Natural and Whole Numbers"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(92)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_92_mat_natural_whole_numbers.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "7307ce0c3fa0833b24801f39481ab64a90134084784d1b199ae470ed7d738b5d"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/92/DOC-LP-2026-000065/v1/lesson_plan_period_92_mat_natural_whole_numbers.pdf",
                version_id: "s3.ver.1.1.2026.tp92.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/92/DOC-LP-2026-000065/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-22T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-22T09:15:00Z"),
            updated_at: ISODate("2026-10-22T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 66: Day 9 (2026-10-22) Period 4 - Science (TP #94, Teacher 15)
        // Chapter: Our Environment and Surroundings | Topic: Water Around Us
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000042"),
            document_id: "DOC-LP-2026-000066",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(94),
                timetable_period_id: NumberInt(94),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-22T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_003",
                chapter_name: "Our Environment and Surroundings",
                topic_id: "sci_topic_013",
                topic_name: "Water Around Us"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(94)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_94_sci_water_around_us.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "44c877a9fa9acc66cddf5bbd6fa7d7eb59da44bc7986c8da90116321585711fa"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/94/DOC-LP-2026-000066/v1/lesson_plan_period_94_sci_water_around_us.pdf",
                version_id: "s3.ver.1.1.2026.tp94.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/94/DOC-LP-2026-000066/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-22T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-22T10:15:00Z"),
            updated_at: ISODate("2026-10-22T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 67: Day 9 (2026-10-22) Period 5 - Social Science (TP #95, Teacher 22)
        // Chapter: Our Society and Environment | Topic: Families and Communities
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000043"),
            document_id: "DOC-LP-2026-000067",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(95),
                timetable_period_id: NumberInt(95),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-22T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_001",
                chapter_name: "Our Society and Environment",
                topic_id: "sst_topic_001",
                topic_name: "Families and Communities"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(95)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_95_sst_families_communities.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "6c835d2e76c2d1ea160bab749e9a3d2d530a013258a3e394eab657b0b569d76a"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/95/DOC-LP-2026-000067/v1/lesson_plan_period_95_sst_families_communities.pdf",
                version_id: "s3.ver.1.1.2026.tp95.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/95/DOC-LP-2026-000067/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-22T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-22T11:00:00Z"),
            updated_at: ISODate("2026-10-22T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 68: Day 9 (2026-10-22) Period 7 - Computer Science (TP #97, Teacher 29)
        // Chapter: Introduction to Computers & Hardware | Topic: Computer Basics
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000044"),
            document_id: "DOC-LP-2026-000068",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(97),
                timetable_period_id: NumberInt(97),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-22T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_001",
                chapter_name: "Introduction to Computers & Hardware",
                topic_id: "csc_topic_001",
                topic_name: "Computer Basics"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(97)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_97_csc_computer_basics.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "ed68ab46dc15caae8d8594ed805681c8375481c3a818bbe51f8b1dd217f527af"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/97/DOC-LP-2026-000068/v1/lesson_plan_period_97_csc_computer_basics.pdf",
                version_id: "s3.ver.1.1.2026.tp97.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/97/DOC-LP-2026-000068/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-22T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-22T12:30:00Z"),
            updated_at: ISODate("2026-10-22T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 69: Day 9 (2026-10-22) Period 8 - Physical Education (TP #98, Teacher 35)
        // Chapter: Athletics & Sprint Training | Topic: Sprint Techniques
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000045"),
            document_id: "DOC-LP-2026-000069",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(98),
                timetable_period_id: NumberInt(98),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-22T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_001",
                chapter_name: "Athletics & Sprint Training",
                topic_id: "pe_topic_001",
                topic_name: "Sprint Techniques"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(98)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_98_pe_sprint_techniques.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "1eeaacf514d0b63623765e9501a0b0d7915cb2b2799c0b3586a2c56cd90e0619"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/98/DOC-LP-2026-000069/v1/lesson_plan_period_98_pe_sprint_techniques.pdf",
                version_id: "s3.ver.1.1.2026.tp98.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/98/DOC-LP-2026-000069/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-22T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-22T13:15:00Z"),
            updated_at: ISODate("2026-10-22T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 70: Day 9 (2026-10-22) Period 10 - English (TP #100, Teacher 1)
        // Chapter: Grammar: Tenses, Active & Passive Voice | Topic: Active Voice
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000046"),
            document_id: "DOC-LP-2026-000070",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(100),
                timetable_period_id: NumberInt(100),
                teacher_id: NumberInt(1),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-22T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_003",
                chapter_name: "Grammar: Tenses, Active & Passive Voice",
                topic_id: "eng_topic_008",
                topic_name: "Active Voice"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(100)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_100_eng_active_voice.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "11602a8a9d34f7d447f08936cbe9f51f817c022b51de0b61e45fb18b32290697"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/100/DOC-LP-2026-000070/v1/lesson_plan_period_100_eng_active_voice.pdf",
                version_id: "s3.ver.1.1.2026.tp100.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/100/DOC-LP-2026-000070/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-22T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-22T14:15:00Z"),
            updated_at: ISODate("2026-10-22T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 71: Day 10 (2026-10-23) Period 1 - English (TP #101, Teacher 1)
        // Chapter: Grammar: Tenses, Active & Passive Voice | Topic: Passive Voice
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000047"),
            document_id: "DOC-LP-2026-000071",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(101),
                timetable_period_id: NumberInt(101),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-23T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_003",
                chapter_name: "Grammar: Tenses, Active & Passive Voice",
                topic_id: "eng_topic_009",
                topic_name: "Passive Voice"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(101)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_101_eng_passive_voice.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "f2c61b8e776eb6ec2544f9c1df609eee2311fbac0a12f62fd694a2e37f9bd15b"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/101/DOC-LP-2026-000071/v1/lesson_plan_period_101_eng_passive_voice.pdf",
                version_id: "s3.ver.1.1.2026.tp101.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/101/DOC-LP-2026-000071/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-23T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-23T08:30:00Z"),
            updated_at: ISODate("2026-10-23T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 72: Day 10 (2026-10-23) Period 2 - Mathematics (TP #102, Teacher 8)
        // Chapter: Number Systems & Rational Numbers | Topic: Integers
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000048"),
            document_id: "DOC-LP-2026-000072",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(102),
                timetable_period_id: NumberInt(102),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-23T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_001",
                chapter_name: "Number Systems & Rational Numbers",
                topic_id: "mat_topic_002",
                topic_name: "Integers"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(102)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_102_mat_integers_arithmetic.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "8300407b62cd6e384ae12b23df37211e24e23b8d1f720c074a4dd2ccc6e5b072"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/102/DOC-LP-2026-000072/v1/lesson_plan_period_102_mat_integers_arithmetic.pdf",
                version_id: "s3.ver.1.1.2026.tp102.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/102/DOC-LP-2026-000072/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-23T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-23T09:15:00Z"),
            updated_at: ISODate("2026-10-23T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 73: Day 10 (2026-10-23) Period 4 - Science (TP #104, Teacher 15)
        // Chapter: Our Environment and Surroundings | Topic: Clean and Safe Environment
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000049"),
            document_id: "DOC-LP-2026-000073",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(104),
                timetable_period_id: NumberInt(104),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-23T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_003",
                chapter_name: "Our Environment and Surroundings",
                topic_id: "sci_topic_014",
                topic_name: "Clean and Safe Environment"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(104)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_104_sci_clean_environment.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "7184890b14d90114a4b8c5103e2bfd1371e886f8dcc814cff1c5520514288550"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/104/DOC-LP-2026-000073/v1/lesson_plan_period_104_sci_clean_environment.pdf",
                version_id: "s3.ver.1.1.2026.tp104.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/104/DOC-LP-2026-000073/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-23T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-23T10:15:00Z"),
            updated_at: ISODate("2026-10-23T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 74: Day 10 (2026-10-23) Period 5 - Social Science (TP #105, Teacher 22)
        // Chapter: Our Society and Environment | Topic: Our Neighborhood
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000004a"),
            document_id: "DOC-LP-2026-000074",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(105),
                timetable_period_id: NumberInt(105),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-23T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_001",
                chapter_name: "Our Society and Environment",
                topic_id: "sst_topic_002",
                topic_name: "Our Neighborhood"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(105)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_105_sst_our_neighborhood.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "a59597e929e54d7f794f008bc984ec31414f83d891765204dfdaad83210007e3"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/105/DOC-LP-2026-000074/v1/lesson_plan_period_105_sst_our_neighborhood.pdf",
                version_id: "s3.ver.1.1.2026.tp105.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/105/DOC-LP-2026-000074/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-23T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-23T11:00:00Z"),
            updated_at: ISODate("2026-10-23T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 75: Day 10 (2026-10-23) Period 7 - Computer Science (TP #107, Teacher 29)
        // Chapter: Introduction to Computers & Hardware | Topic: Input and Output Devices
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000004b"),
            document_id: "DOC-LP-2026-000075",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(107),
                timetable_period_id: NumberInt(107),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-23T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_001",
                chapter_name: "Introduction to Computers & Hardware",
                topic_id: "csc_topic_002",
                topic_name: "Input and Output Devices"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(107)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_107_csc_input_output_devices.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "5ef52ec124029291c9fd103ba6b8172c93f5e46ecad1d8d7208cefecda79f7e6"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/107/DOC-LP-2026-000075/v1/lesson_plan_period_107_csc_input_output_devices.pdf",
                version_id: "s3.ver.1.1.2026.tp107.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/107/DOC-LP-2026-000075/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-23T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-23T12:30:00Z"),
            updated_at: ISODate("2026-10-23T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 76: Day 10 (2026-10-23) Period 8 - Physical Education (TP #108, Teacher 35)
        // Chapter: Athletics & Sprint Training | Topic: Starting and Acceleration
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000004c"),
            document_id: "DOC-LP-2026-000076",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(108),
                timetable_period_id: NumberInt(108),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-23T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_001",
                chapter_name: "Athletics & Sprint Training",
                topic_id: "pe_topic_002",
                topic_name: "Starting and Acceleration"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(108)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_108_pe_starting_acceleration.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "d495526a69b628c835d433d2e16f51ff54b0d3006cbf6faced7a45ac1cd9b926"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/108/DOC-LP-2026-000076/v1/lesson_plan_period_108_pe_starting_acceleration.pdf",
                version_id: "s3.ver.1.1.2026.tp108.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/108/DOC-LP-2026-000076/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-23T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-23T13:15:00Z"),
            updated_at: ISODate("2026-10-23T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 77: Day 10 (2026-10-23) Period 10 - English (TP #110, Teacher 1)
        // Chapter: English Literature & Comprehension | Topic: Poetry and Prose
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000004d"),
            document_id: "DOC-LP-2026-000077",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(110),
                timetable_period_id: NumberInt(110),
                teacher_id: NumberInt(1),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-23T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_001",
                chapter_name: "English Literature & Comprehension",
                topic_id: "eng_topic_001",
                topic_name: "Poetry and Prose"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(110)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_110_eng_poetry_prose.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "78e94ee0c9bdff77f92ca9a369ecf1706616fc613bfc15146783f2e6c4f6becf"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/110/DOC-LP-2026-000077/v1/lesson_plan_period_110_eng_poetry_prose.pdf",
                version_id: "s3.ver.1.1.2026.tp110.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/110/DOC-LP-2026-000077/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-23T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-23T14:15:00Z"),
            updated_at: ISODate("2026-10-23T14:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 78: Day 11 (2026-10-24) Period 1 - English (TP #111, Teacher 1)
        // Chapter: English Literature & Comprehension | Topic: Literary Devices
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000004e"),
            document_id: "DOC-LP-2026-000078",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(111),
                timetable_period_id: NumberInt(111),
                teacher_id: NumberInt(1),
                period_number: NumberInt(1),
                period_date: ISODate("2026-10-24T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_001",
                chapter_name: "English Literature & Comprehension",
                topic_id: "eng_topic_002",
                topic_name: "Literary Devices"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(111)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_111_eng_literary_devices.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "65fe5bd58adebf09b56f90e8dea6e8a6402d544046fac64183cb709061b37225"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/111/DOC-LP-2026-000078/v1/lesson_plan_period_111_eng_literary_devices.pdf",
                version_id: "s3.ver.1.1.2026.tp111.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/111/DOC-LP-2026-000078/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-24T08:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-24T08:30:00Z"),
            updated_at: ISODate("2026-10-24T08:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 79: Day 11 (2026-10-24) Period 2 - Mathematics (TP #112, Teacher 8)
        // Chapter: Number Systems & Rational Numbers | Topic: Rational Numbers
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b000000000000000004f"),
            document_id: "DOC-LP-2026-000079",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(112),
                timetable_period_id: NumberInt(112),
                teacher_id: NumberInt(8),
                period_number: NumberInt(2),
                period_date: ISODate("2026-10-24T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(2),
                chapter_id: "mat_ch_001",
                chapter_name: "Number Systems & Rational Numbers",
                topic_id: "mat_topic_003",
                topic_name: "Rational Numbers"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(112)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_112_mat_rational_numbers.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "01f552980a38b3ebb762f369289b2df5b6df564424c739fb3ce8b84ded710d7b"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/112/DOC-LP-2026-000079/v1/lesson_plan_period_112_mat_rational_numbers.pdf",
                version_id: "s3.ver.1.1.2026.tp112.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(8),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/112/DOC-LP-2026-000079/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-24T09:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-24T09:15:00Z"),
            updated_at: ISODate("2026-10-24T09:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 80: Day 11 (2026-10-24) Period 4 - Science (TP #114, Teacher 15)
        // Chapter: Our Environment and Surroundings | Topic: Protecting Our Environment
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000050"),
            document_id: "DOC-LP-2026-000080",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(114),
                timetable_period_id: NumberInt(114),
                teacher_id: NumberInt(15),
                period_number: NumberInt(4),
                period_date: ISODate("2026-10-24T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(3),
                chapter_id: "sci_ch_003",
                chapter_name: "Our Environment and Surroundings",
                topic_id: "sci_topic_015",
                topic_name: "Protecting Our Environment"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(114)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_114_sci_environmental_protection.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "a917c0049fb77b7b245faabce6bd3cd3e559ec53bf28303072acdec44346e778"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/114/DOC-LP-2026-000080/v1/lesson_plan_period_114_sci_environmental_protection.pdf",
                version_id: "s3.ver.1.1.2026.tp114.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(15),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/114/DOC-LP-2026-000080/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-24T10:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-24T10:15:00Z"),
            updated_at: ISODate("2026-10-24T10:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 81: Day 11 (2026-10-24) Period 5 - Social Science (TP #115, Teacher 22)
        // Chapter: Our Society and Environment | Topic: Community Helpers
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000051"),
            document_id: "DOC-LP-2026-000081",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(115),
                timetable_period_id: NumberInt(115),
                teacher_id: NumberInt(22),
                period_number: NumberInt(5),
                period_date: ISODate("2026-10-24T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(4),
                chapter_id: "sst_ch_001",
                chapter_name: "Our Society and Environment",
                topic_id: "sst_topic_003",
                topic_name: "Community Helpers"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(115)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_115_sst_community_helpers.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "38806f54312c44292ba258769edfe24ab9b7928c2f5aaf310b94463b6357e9c0"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/115/DOC-LP-2026-000081/v1/lesson_plan_period_115_sst_community_helpers.pdf",
                version_id: "s3.ver.1.1.2026.tp115.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(22),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/115/DOC-LP-2026-000081/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-24T11:00:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-24T11:00:00Z"),
            updated_at: ISODate("2026-10-24T11:00:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 82: Day 11 (2026-10-24) Period 7 - Computer Science (TP #117, Teacher 29)
        // Chapter: Introduction to Computers & Hardware | Topic: Storage Devices
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000052"),
            document_id: "DOC-LP-2026-000082",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(117),
                timetable_period_id: NumberInt(117),
                teacher_id: NumberInt(29),
                period_number: NumberInt(7),
                period_date: ISODate("2026-10-24T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(5),
                chapter_id: "csc_ch_001",
                chapter_name: "Introduction to Computers & Hardware",
                topic_id: "csc_topic_003",
                topic_name: "Storage Devices"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(117)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_117_csc_storage_devices.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "2376980b56f1a4e1ccce2076b1a2d3b7f8af5fb4de2246039b4cb35d4f7f0440"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/117/DOC-LP-2026-000082/v1/lesson_plan_period_117_csc_storage_devices.pdf",
                version_id: "s3.ver.1.1.2026.tp117.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(29),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/117/DOC-LP-2026-000082/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-24T12:30:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-24T12:30:00Z"),
            updated_at: ISODate("2026-10-24T12:30:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 83: Day 11 (2026-10-24) Period 8 - Physical Education (TP #118, Teacher 35)
        // Chapter: Athletics & Sprint Training | Topic: Endurance Training
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000053"),
            document_id: "DOC-LP-2026-000083",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(118),
                timetable_period_id: NumberInt(118),
                teacher_id: NumberInt(35),
                period_number: NumberInt(8),
                period_date: ISODate("2026-10-24T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(6),
                chapter_id: "pe_ch_001",
                chapter_name: "Athletics & Sprint Training",
                topic_id: "pe_topic_003",
                topic_name: "Endurance Training"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(118)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_118_pe_endurance_training.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "cf6609b7b5f465a8151c7f9c95c48b19e9929cc487835cc9b50cfbd894d28e0e"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/118/DOC-LP-2026-000083/v1/lesson_plan_period_118_pe_endurance_training.pdf",
                version_id: "s3.ver.1.1.2026.tp118.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(35),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/118/DOC-LP-2026-000083/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-24T13:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-24T13:15:00Z"),
            updated_at: ISODate("2026-10-24T13:15:00Z")
        },
        // ---------------------------------------------------------------------
        // DOC 84: Day 11 (2026-10-24) Period 10 - English (TP #120, Teacher 1)
        // Chapter: English Literature & Comprehension | Topic: Character Analysis
        // ---------------------------------------------------------------------
        {
            _id: ObjectId("6724b0000000000000000054"),
            document_id: "DOC-LP-2026-000084",
            tenant: {
                school_id: NumberInt(1),
                branch_id: NumberInt(1),
                academic_year_id: NumberInt(1)
            },
            lesson_plan: {
                lesson_plan_id: NumberInt(120),
                timetable_period_id: NumberInt(120),
                teacher_id: NumberInt(1),
                period_number: NumberInt(10),
                period_date: ISODate("2026-10-24T00:00:00Z")
            },
            academic_scope: {
                class_id: NumberInt(1),
                section_id: NumberInt(1),
                subject_id: NumberInt(1),
                chapter_id: "eng_ch_001",
                chapter_name: "English Literature & Comprehension",
                topic_id: "eng_topic_003",
                topic_name: "Character Analysis"
            },
            owner: {
                entity_type: "LESSON_PLAN",
                entity_id: NumberInt(120)
            },
            classification: {
                category: "LESSON_PLAN",
                sub_category: "LESSON_PLAN_DOCUMENT",
                attachment_type: "RESOURCE"
            },
            file: {
                original_name: "lesson_plan_period_120_eng_character_analysis.pdf",
                extension: "pdf",
                mime_type: "application/pdf",
                size_bytes: NumberInt(1572864),
                checksum_sha256: "1b92bf30f2dbdb4883af9f67b332b8b3582c66debbdb87cfeb085a83c02be56b"
            },
            storage: {
                provider: "AWS_S3",
                bucket: "thinkigen-school-documents-private",
                object_key: "lessons/1/1/1/120/DOC-LP-2026-000084/v1/lesson_plan_period_120_eng_character_analysis.pdf",
                version_id: "s3.ver.1.1.2026.tp120.001"
            },
            security: {
                visibility: "RESTRICTED"
            },
            lifecycle: {
                status: "ACTIVE",
                deleted_at: null,
                deleted_by: null
            },
            uploaded_by: NumberInt(1),
            updated_by: null,
            preview: {
                available: true,
                object_key: "lessons/1/1/1/120/DOC-LP-2026-000084/v1/previews/thumb.png",
                mime_type: "image/png"
            },
            processing: {
                status: "COMPLETED",
                processed_at: ISODate("2026-10-24T14:15:00Z"),
                processor_version: "doc-pipeline-v2.4",
                error_code: null
            },
            storage_cleanup: null,
            created_at: ISODate("2026-10-24T14:15:00Z"),
            updated_at: ISODate("2026-10-24T14:15:00Z")
        }
    ];

    // -------------------------------------------------------------------------
    // STEP 3: Insert 84 New Timetable-Driven Lesson Plan Documents
    // -------------------------------------------------------------------------
    print("\n[2/3] Inserting " + documents.length + " new timetable-driven lesson plan documents...");
    var insertResult = targetDb[COLLECTION_NAME].insertMany(documents);
    print("      Inserted " + Object.keys(insertResult.insertedIds).length + " documents.");

    // -------------------------------------------------------------------------
    // STEP 4: Verification Count
    // -------------------------------------------------------------------------
    var totalCount = targetDb[COLLECTION_NAME].countDocuments({ "tenant.school_id": 1, "academic_scope.class_id": 1, "academic_scope.section_id": 1 });
    print("\n[3/3] Verification: Active documents for Class 1 Section 1: " + totalCount);
    print("\n[SUCCESS] Successfully seeded all " + documents.length + " timetable period lesson plan PDF documents with timetable_period_id, dates, chapter names, and topic names.");
})();

# Thinkigen Documents

`thinkigen_documents` is the central MongoDB metadata collection for files shared by SQL-backed Thinkigen modules.

- **`owner.entity_type === "STUDENT"`** stores separate **`copies.softcopy`** (AWS S3 file + storage metadata) and **`copies.hardcopy`** (`{ status: "SUBMITTED" | "NOT_SUBMITTED" }`) representations.
- **All non-student modules** (`TEACHER`, `ANNOUNCEMENT`, `ASSIGNMENT`, `HOMEWORK`, `LEAVE`, `GRIEVANCE`, `COMMUNICATION`, `COMMUNITY_POST`, `TEACHER_LEAVE_APPLICATION`, `TEACHER_GRIEVANCE`) keep their existing top-level `file` and `storage` structure **unchanged**.
- Connect and Learning Hub resource collections retain their own collections and schemas.

## Storage Boundary

- SQL Server / Azure SQL owns business entities, relationships, users, and authorization facts.
- MongoDB owns document and file metadata only.
- **AWS S3** owns digital file bytes (`provider = "AWS_S3"`, `bucket`, `object_key`, nullable `version_id`).
- FastAPI authenticates, validates SQL ownership and tenant scope, manages S3 uploads, and generates short-lived presigned URLs on demand.
- Never store binary payloads, permanent URLs, presigned URLs, credentials, or complete SQL entities in MongoDB.

Tenant, academic scope, owner, and user identifiers accept both BSON `int` (`NumberInt`) and BSON `long` (`NumberLong`) to align with SQL Server `BIGINT` keys. `owner.entity_id` also accepts an application-generated string such as `STU-000001`.

## Apply & Migrate

For a fresh setup:
```javascript
load("database/mongo/collections/023_thinkigen_documents.js");
```

For an existing database (back up `STUDENT` records first via `mongodump` / Compass JSON export, then migrate existing `STUDENT` records into `copies.{softcopy, hardcopy}`, rebuild partial unique indexes, and enforce `collMod`):
```javascript
load("database/mongo/scripts/026_migrate_thinkigen_documents_student_copies.js");
```

| Module | `owner.entity_type` | `classification.category` | Digital Storage Location |
|---|---|---|---|
| **Student** | `STUDENT` | `STUDENT_DOCUMENT` | `copies.softcopy.{status, file, storage}` + `copies.hardcopy.status` |
| Teacher | `TEACHER` | `TEACHER_DOCUMENT` | Top-level `file` + `storage` |
| Announcement | `ANNOUNCEMENT` | `ANNOUNCEMENT` | Top-level `file` + `storage` |
| Assignment | `ASSIGNMENT` | `ASSIGNMENT` | Top-level `file` + `storage` |
| Homework | `HOMEWORK` | `HOMEWORK` | Top-level `file` + `storage` |
| Student Leave | `LEAVE` | `STUDENT_LEAVE` | Top-level `file` + `storage` |
| Student Grievance | `GRIEVANCE` | `GRIEVANCE` | Top-level `file` + `storage` |
| Connect Communication | `COMMUNICATION` | `COMMUNICATION` | Top-level `file` + `storage` |
| Connect Community Post | `COMMUNITY_POST` | `COMMUNITY` | Top-level `file` + `storage` |
| Teacher Leave | `TEACHER_LEAVE_APPLICATION` | `TEACHER_LEAVE` | Top-level `file` + `storage` (`SUPPORTING_DOCUMENT`) |
| Teacher Grievance | `TEACHER_GRIEVANCE` | `TEACHER_GRIEVANCE` | Top-level `file` + `storage` (`EVIDENCE`) |

Allowed `classification.attachment_type` values: `ATTACHMENT`, `EVIDENCE`, `SUPPORTING_DOCUMENT`, `CERTIFICATE`, `PROFILE_IMAGE`, `REFERENCE`, `RESOURCE`, `MEDIA`.

---

## Student Document Rules (`copies.softcopy` & `copies.hardcopy`)

1. **`copies.softcopy`** *(nullable object)*:
   - `status`: `"AVAILABLE"` | `"MISSING"` | `"PROCESSING"` | `"FAILED"`
   - `file`: `{ original_name, extension, mime_type, size_bytes, checksum_sha256 }`
   - `storage`: `{ provider: "AWS_S3", bucket, object_key, version_id }`
   - May be `null` when no digital file has been uploaded.
2. **`copies.hardcopy`** *(required object)*:
   - Contains **only** `status`: `"SUBMITTED"` | `"NOT_SUBMITTED"` (`additionalProperties: false` — no extra fields allowed).
3. **Supported Scenarios:**
   - **Scenario A (Both available):** `copies.softcopy.status = "AVAILABLE"` AND `copies.hardcopy.status = "SUBMITTED"`
   - **Scenario B (Softcopy only):** `copies.softcopy.status = "AVAILABLE"` AND `copies.hardcopy.status = "NOT_SUBMITTED"`
   - **Scenario C (Hardcopy only):** `copies.softcopy = null` AND `copies.hardcopy.status = "SUBMITTED"`
   - **Disallowed:** Both unavailable (`softcopy` null/non-`AVAILABLE` AND `hardcopy.status = "NOT_SUBMITTED"`) is rejected with MongoDB Error `121`.

### Before-and-After Student Document JSON

#### Before (Legacy Student Record)
```json
{
  "document_id": "DOC-STU-2026-0001",
  "tenant": { "school_id": 101, "branch_id": 1, "academic_year_id": 2026 },
  "owner": { "entity_type": "STUDENT", "entity_id": 5001 },
  "classification": {
    "category": "STUDENT_DOCUMENT",
    "sub_category": "BIRTH_CERTIFICATE",
    "attachment_type": "CERTIFICATE"
  },
  "file": {
    "original_name": "birth_certificate.pdf",
    "extension": "pdf",
    "mime_type": "application/pdf",
    "size_bytes": 245678,
    "checksum_sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
  },
  "storage": {
    "provider": "AWS_S3",
    "bucket": "thinkigen-private-documents",
    "object_key": "school/101/students/5001/document.pdf",
    "version_id": null
  },
  "security": { "visibility": "PRIVATE" },
  "lifecycle": { "status": "ACTIVE", "deleted_at": null, "deleted_by": null },
  "uploaded_by": 1,
  "created_at": "2026-06-15T10:00:00Z",
  "updated_at": "2026-06-15T10:00:00Z"
}
```

#### After (Migrated Student Record — `copies` Structure)
```json
{
  "document_id": "DOC-STU-2026-0001",
  "document_no": "BC-2026-0001",
  "tenant": { "school_id": 101, "branch_id": 1, "academic_year_id": 2026 },
  "owner": { "entity_type": "STUDENT", "entity_id": 5001 },
  "classification": {
    "category": "STUDENT_DOCUMENT",
    "sub_category": "BIRTH_CERTIFICATE",
    "attachment_type": "CERTIFICATE"
  },
  "copies": {
    "softcopy": {
      "status": "AVAILABLE",
      "file": {
        "original_name": "birth_certificate.pdf",
        "extension": "pdf",
        "mime_type": "application/pdf",
        "size_bytes": 245678,
        "checksum_sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
      },
      "storage": {
        "provider": "AWS_S3",
        "bucket": "thinkigen-private-documents",
        "object_key": "school/101/students/5001/document.pdf",
        "version_id": null
      }
    },
    "hardcopy": {
      "status": "NOT_SUBMITTED"
    }
  },
  "security": { "visibility": "PRIVATE" },
  "lifecycle": { "status": "ACTIVE", "deleted_at": null, "deleted_by": null },
  "uploaded_by": 1,
  "uploaded_by_name": "Admin User",
  "created_at": "2026-06-15T10:00:00Z",
  "updated_at": "2026-12-07T10:35:00Z"
}
```

---

## FastAPI Request & Response Examples (Student Documents)

FastAPI must support all 3 creation scenarios and independent copy updates without overwriting the sibling copy (`$set` on `"copies.softcopy"` or `"copies.hardcopy.status"` rather than replacing `"copies"` blindly).

### 1. Create with Both Copies (Scenario A) — `POST /api/v1/students/{student_id}/documents`
```json
{
  "document_no": "TC-2026-00412",
  "sub_category": "TRANSFER_CERTIFICATE",
  "attachment_type": "CERTIFICATE",
  "softcopy": {
    "status": "AVAILABLE",
    "file": {
      "original_name": "transfer_certificate.pdf",
      "extension": "pdf",
      "mime_type": "application/pdf",
      "size_bytes": 245678,
      "checksum_sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
    },
    "storage": {
      "provider": "AWS_S3",
      "bucket": "thinkigen-private-documents",
      "object_key": "school/101/students/5001/DOC-STU-2026-0001/transfer_certificate.pdf",
      "version_id": null
    }
  },
  "hardcopy": {
    "status": "SUBMITTED"
  }
}
```

### 2. Create Softcopy Only (Scenario B) — `POST /api/v1/students/{student_id}/documents`
```json
{
  "sub_category": "BIRTH_CERTIFICATE",
  "attachment_type": "CERTIFICATE",
  "softcopy": {
    "status": "AVAILABLE",
    "file": {
      "original_name": "birth_certificate.pdf",
      "extension": "pdf",
      "mime_type": "application/pdf",
      "size_bytes": 184320,
      "checksum_sha256": "abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789"
    },
    "storage": {
      "provider": "AWS_S3",
      "bucket": "thinkigen-private-documents",
      "object_key": "school/101/students/5001/DOC-STU-2026-0002/birth_certificate.pdf",
      "version_id": null
    }
  },
  "hardcopy": {
    "status": "NOT_SUBMITTED"
  }
}
```

### 3. Create Hardcopy Only (Scenario C) — `POST /api/v1/students/{student_id}/documents`
```json
{
  "sub_category": "MEDICAL_FITNESS_CERTIFICATE",
  "attachment_type": "SUPPORTING_DOCUMENT",
  "softcopy": null,
  "hardcopy": {
    "status": "SUBMITTED"
  }
}
```

### 4. Update Hardcopy Independently — `PATCH /api/v1/students/{student_id}/documents/{document_id}/hardcopy`
Request:
```json
{
  "status": "SUBMITTED"
}
```
MongoDB atomic update (preserves `copies.softcopy`):
```javascript
db.thinkigen_documents.updateOne(
  { "tenant.school_id": 101, "owner.entity_type": "STUDENT", "owner.entity_id": 5001, document_id: "DOC-STU-2026-0002" },
  { $set: { "copies.hardcopy.status": "SUBMITTED", updated_by: 1, updated_at: new Date() } }
);
```

### 5. Update Softcopy Independently — `PUT /api/v1/students/{student_id}/documents/{document_id}/softcopy`
Request:
```json
{
  "status": "AVAILABLE",
  "file": {
    "original_name": "medical_scan.pdf",
    "extension": "pdf",
    "mime_type": "application/pdf",
    "size_bytes": 156000,
    "checksum_sha256": "1111111111111111111111111111111111111111111111111111111111111111"
  },
  "storage": {
    "provider": "AWS_S3",
    "bucket": "thinkigen-private-documents",
    "object_key": "school/101/students/5001/DOC-STU-2026-0003/medical_scan.pdf",
    "version_id": null
  }
}
```
MongoDB atomic update (preserves `copies.hardcopy` and appends prior version to `previous_versions` if replacing):
```javascript
db.thinkigen_documents.updateOne(
  { "tenant.school_id": 101, "owner.entity_type": "STUDENT", "owner.entity_id": 5001, document_id: "DOC-STU-2026-0003" },
  { $set: { "copies.softcopy": softcopyPayload, updated_by: 1, updated_at: new Date() } }
);
```

### 6. Unified Response — `GET /api/v1/students/{student_id}/documents/{document_id}`
```json
{
  "document_id": "DOC-STU-2026-0001",
  "document_no": "TC-2026-00412",
  "owner": { "entity_type": "STUDENT", "entity_id": 5001 },
  "classification": {
    "category": "STUDENT_DOCUMENT",
    "sub_category": "TRANSFER_CERTIFICATE",
    "attachment_type": "CERTIFICATE"
  },
  "copies": {
    "softcopy": {
      "status": "AVAILABLE",
      "file": {
        "original_name": "transfer_certificate.pdf",
        "extension": "pdf",
        "mime_type": "application/pdf",
        "size_bytes": 245678,
        "checksum_sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
      },
      "storage": {
        "provider": "AWS_S3",
        "bucket": "thinkigen-private-documents",
        "object_key": "school/101/students/5001/DOC-STU-2026-0001/transfer_certificate.pdf",
        "version_id": null
      },
      "presigned_download_url": "https://thinkigen-private-documents.s3.amazonaws.com/..."
    },
    "hardcopy": {
      "status": "SUBMITTED"
    }
  },
  "lifecycle": { "status": "ACTIVE", "deleted_at": null, "deleted_by": null },
  "uploaded_by": 1,
  "uploaded_by_name": "Admin User",
  "created_at": "2026-06-15T09:59:00Z",
  "updated_at": "2026-06-15T10:00:05Z"
}
```

---

## Indexes

- `uq_thinkigen_documents_document_id`: Unique public `document_id`.
- `ix_thinkigen_documents_tenant_owner_status`: Tenant-safe owner/status lookup.
- `ix_thinkigen_documents_tenant_owner_newest`: Tenant-safe newest-first owner listing.
- `uq_thinkigen_documents_s3_object`: Partial unique index (`{ "storage.object_key": { $type: "string" } }`) for non-student top-level `storage`.
- `uq_thinkigen_documents_student_softcopy_s3_object`: Partial unique index (`{ "copies.softcopy.storage.object_key": { $type: "string" } }`) for `STUDENT` softcopy S3 keys (allows multiple `softcopy: null` hardcopy-only records).
- `ix_thinkigen_documents_communication_message`: Connect message attachment listing.
- `ix_thinkigen_documents_communication_conversation`: Connect conversation attachment listing.
- `ix_thinkigen_documents_communication_message_id`: Message-scoped attachment lookup.
- `ix_thinkigen_documents_community`: Connect community post attachments.
- `ix_thinkigen_documents_tenant_checksum`: Tenant-scoped SHA-256 lookup for non-student modules.
- `ix_thinkigen_documents_student_softcopy_checksum`: Partial SHA-256 lookup (`{ "copies.softcopy.file.checksum_sha256": { $type: "string" } }`) for `STUDENT` softcopy files.
- `ix_thinkigen_documents_lifecycle_cleanup`: Partial index for `UPLOADING` / `FAILED` / `QUARANTINED` cleanup workers.
- `ix_thinkigen_documents_tenant_document_no`: Partial index for `document_no` lookups within a school.
- `ix_thinkigen_documents_academic_scope`: Partial index for class/section-scoped `STUDENT` documents.

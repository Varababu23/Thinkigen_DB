/*
    Collection: class_subject_syllabus
    Purpose: Master curriculum structure and syllabus document metadata for a class + subject + academic year.
    Important: this is SHARED across all sections of the same class + subject within a branch.
    It does NOT contain section_id.
*/

var validator = {
    $jsonSchema: {
        bsonType: "object",
        required: [
            "school_id",
            "branch_id",
            "academic_year_id",
            "class_id",
            "subject_id",
            "syllabus_version",
            "upload_status",
            "chapters",
            "is_active",
            "created_at",
            "updated_at"
        ],
        additionalProperties: false,
        properties: {
            _id: { bsonType: "objectId" },
            school_id: { bsonType: "string", minLength: 1, maxLength: 128 },
            branch_id: { bsonType: "string", minLength: 1, maxLength: 128 },
            academic_year_id: { bsonType: "string", minLength: 1, maxLength: 128 },
            class_id: { bsonType: "string", minLength: 1, maxLength: 128 },
            subject_id: { bsonType: "string", minLength: 1, maxLength: 128 },
            syllabus_version: { bsonType: "int", minimum: 1 },
            upload_status: {
                bsonType: "string",
                enum: ["uploaded", "pending"]
            },
            file: {
                bsonType: ["object", "null"],
                required: [
                    "original_name",
                    "extension",
                    "mime_type",
                    "size_bytes",
                    "checksum_sha256"
                ],
                additionalProperties: false,
                properties: {
                    original_name: {
                        bsonType: "string",
                        minLength: 1,
                        maxLength: 255
                    },
                    extension: {
                        bsonType: "string",
                        pattern: "^\\.?[a-z0-9]{1,16}$"
                    },
                    mime_type: {
                        bsonType: "string",
                        pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                        minLength: 3,
                        maxLength: 200
                    },
                    size_bytes: {
                        bsonType: ["int", "long"],
                        minimum: 1
                    },
                    checksum_sha256: {
                        bsonType: "string",
                        pattern: "^[a-f0-9]{64}$"
                    }
                }
            },
            storage: {
                bsonType: ["object", "null"],
                required: ["provider", "bucket", "object_key"],
                additionalProperties: false,
                properties: {
                    provider: {
                        bsonType: "string",
                        enum: ["AWS_S3"]
                    },
                    bucket: {
                        bsonType: "string",
                        minLength: 3,
                        maxLength: 63
                    },
                    object_key: {
                        bsonType: "string",
                        minLength: 1,
                        maxLength: 1024
                    }
                }
            },
            chapters: {
                bsonType: "array",
                minItems: 0,
                items: {
                    bsonType: "object",
                    required: ["chapter_id", "title", "display_order", "is_locked", "topics"],
                    additionalProperties: false,
                    properties: {
                        chapter_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                        title: { bsonType: "string", minLength: 1, maxLength: 200 },
                        display_order: { bsonType: "int", minimum: 1 },
                        is_locked: { bsonType: "bool" },
                        topics: {
                            bsonType: "array",
                            minItems: 0,
                            items: {
                                bsonType: "object",
                                required: ["topic_id", "number", "title", "display_order"],
                                additionalProperties: false,
                                properties: {
                                    topic_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                                    number: { bsonType: "string", minLength: 1, maxLength: 20 },
                                    title: { bsonType: "string", minLength: 1, maxLength: 200 },
                                    description: { bsonType: ["string", "null"], maxLength: 4000 },
                                    learning_objective: { bsonType: ["string", "null"], maxLength: 2000 },
                                    display_order: { bsonType: "int", minimum: 1 }
                                }
                            }
                        }
                    }
                }
            },
            is_active: { bsonType: "bool" },
            created_at: { bsonType: "date" },
            updated_at: { bsonType: "date" },
            created_by: { bsonType: ["string", "null"], maxLength: 128 },
            updated_by: { bsonType: ["string", "null"], maxLength: 128 }
        },
        anyOf: [
            {
                properties: {
                    upload_status: { enum: ["uploaded"] },
                    file: { bsonType: "object" },
                    storage: { bsonType: "object" }
                },
                required: ["file", "storage"]
            },
            {
                properties: {
                    upload_status: { enum: ["pending"] },
                    file: { bsonType: "null" },
                    storage: { bsonType: "null" }
                }
            }
        ]
    }
};

if (!db.getCollectionNames().includes("class_subject_syllabus")) {
    db.createCollection("class_subject_syllabus", {
        validator: validator,
        validationLevel: "strict",
        validationAction: "error"
    });
} else {
    db.runCommand({
        collMod: "class_subject_syllabus",
        validator: validator,
        validationLevel: "moderate",
        validationAction: "error"
    });

    db.class_subject_syllabus.updateMany(
        {
            $or: [
                { upload_status: { $exists: false } },
                { upload_status: null }
            ]
        },
        [
            {
                $set: {
                    upload_status: {
                        $cond: [
                            {
                                $and: [
                                    { $eq: [{ $type: "$file" }, "object"] },
                                    { $eq: [{ $type: "$storage" }, "object"] }
                                ]
                            },
                            "uploaded",
                            "pending"
                        ]
                    },
                    file: { $ifNull: ["$file", null] },
                    storage: { $ifNull: ["$storage", null] }
                }
            }
        ]
    );

    db.runCommand({
        collMod: "class_subject_syllabus",
        validator: validator,
        validationLevel: "strict",
        validationAction: "error"
    });
}

if (!db.class_subject_syllabus.getIndexes().some(function (idx) {
    return idx.name === "uq_syllabus_version_scope";
})) {
    db.class_subject_syllabus.createIndex(
        {
            school_id: 1,
            branch_id: 1,
            academic_year_id: 1,
            class_id: 1,
            subject_id: 1,
            syllabus_version: 1
        },
        { unique: true, name: "uq_syllabus_version_scope" }
    );
}

if (!db.class_subject_syllabus.getIndexes().some(function (idx) {
    return idx.name === "uq_syllabus_active_scope";
})) {
    db.class_subject_syllabus.createIndex(
        {
            school_id: 1,
            branch_id: 1,
            academic_year_id: 1,
            class_id: 1,
            subject_id: 1,
            is_active: 1
        },
        {
            unique: true,
            partialFilterExpression: { is_active: true },
            name: "uq_syllabus_active_scope"
        }
    );
}

if (!db.class_subject_syllabus.getIndexes().some(function (idx) {
    return idx.name === "ix_syllabus_scope_active";
})) {
    db.class_subject_syllabus.createIndex(
        {
            school_id: 1,
            branch_id: 1,
            academic_year_id: 1,
            class_id: 1,
            subject_id: 1,
            is_active: 1,
            syllabus_version: -1
        },
        { name: "ix_syllabus_scope_active" }
    );
}

if (!db.class_subject_syllabus.getIndexes().some(function (idx) {
    return idx.name === "ix_syllabus_upload_status";
})) {
    db.class_subject_syllabus.createIndex(
        {
            school_id: 1,
            branch_id: 1,
            academic_year_id: 1,
            upload_status: 1,
            is_active: 1
        },
        { name: "ix_syllabus_upload_status" }
    );
}


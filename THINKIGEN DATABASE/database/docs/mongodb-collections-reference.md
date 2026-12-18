# Thinkigen MongoDB — Collections Reference

SQL Server remains the ERP system of record.
MongoDB stores Compass / Learning Hub / Connect documents and auth session hashes.
One Organization = one Mongo database (same isolation as SQL).

Related: [full-table-reference.md](./full-table-reference.md) · `database/mongo/README.md`

This document includes the **full `createCollection` validation script** for every collection,
generated from `database/mongo/collections/*.js`.

SQL BIGINT IDs must be stored as `NumberLong` in Mongo.

---

## Collection index

| Domain | Collection | Source script |
|--------|------------|---------------|
| Overview | `student_mission_control_daily` | `001_student_mission_control_daily.js` |
| Overview | `student_compass_intelligence_daily` | `002_student_compass_intelligence_daily.js` |
| Overview | `student_learning_health_daily` | `003_student_learning_health_daily.js` |
| Learning Hub | `class_subject_syllabus` | `004_class_subject_syllabus.js` |
| Learning Hub | `learning_resource` | `005_learning_resource(documets).js` |
| Learning Hub | `exam_paper` | `05_exam_paper.js` |
| Connect | `connect_conversation` | `008_connect_conversation.js` |
| Connect | `connect_meeting` | `009_connect_meeting.js` |
| Connect | `connect_community` | `010_connect_community.js` |
| Connect | `connect_community_member` | `011_connect_community_member.js` |
| Connect | `connect_community_join_request` | `012_connect_community_join_request.js` |
| Connect | `connect_community_post` | `013_connect_community_post.js` |
| Connect | `connect_community_post_like` | `015_connect_community_post_like.js` |
| Connect | `connect_community_discussion` | `016_connect_community_discussion.js` |
| Connect | `connect_community_poll` | `018_connect_community_poll.js` |
| Connect | `connect_community_poll_vote` | `019_connect_community_poll_vote.js` |
| Auth | `user_jwt_token` | `020_user_jwt_token.js` |
| Shared Documents | `thinkigen_documents` | `023_thinkigen_documents.js` |
| Career Explorer | `career_industries` | `025_career_explorer.js` |
| Career Explorer | `career_paths` | `025_career_explorer.js` |
| Other | `024_connect_community_production_hardening` | `024_connect_community_production_hardening.js` |
| Other | `connect_conversation_user_state` | `020_connect_conversation_user_state.js` |
| Other | `course_progress` | `021_course_progress.js` |
| Other | `lesson_plan_documents` | `028_lesson_plan_documents.js` |
| Other | `student_last_learning_resource` | `022_student_last_learning_resource.js` |
| Other | `student_subject_attentions` | `027_student_subject_attentions.js` |
| Other | `teacher_daily_progress_checklist` | `026_teacher_daily_progress_checklist.js` |

**Total collections:** 27

---

## Overview

### `student_mission_control_daily`

- **Source:** `database/mongo/collections/001_student_mission_control_daily.js`
- **Purpose:** Compass-generated Mission Control snapshot (one document per student per calendar day)

**Indexes**

- `uq_mc_student_day` — `{ student_id: 1, as_of_date: 1 }` [unique]
- `ix_mc_scope_day` — `{ school_id: 1, section_id: 1, as_of_date: 1 }`

**Validation script**

```javascript
db.createCollection("student_mission_control_daily", {
        validator: {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "student_id",
                    "school_id",
                    "branch_id",
                    "academic_year_id",
                    "class_id",
                    "section_id",
                    "as_of_date",
                    "generated_at",
                    "readiness",
                    "motivational_note"
                ],
                additionalProperties: false,
                properties: {
                    _id: { bsonType: "objectId" },
                    student_id: { bsonType: ["int", "long"] },
                    school_id: { bsonType: ["int", "long"] },
                    branch_id: { bsonType: ["int", "long"] },
                    academic_year_id: { bsonType: ["int", "long"] },
                    class_id: { bsonType: ["int", "long"] },
                    section_id: { bsonType: ["int", "long"] },
                    as_of_date: { bsonType: "date" },
                    start_my_day_at: { bsonType: ["date", "null"] },
                    generated_at: { bsonType: "date" },
                    model_version: { bsonType: ["string", "null"], maxLength: 50 },
                    daily_attendance: {
                        bsonType: ["object", "null"],
                        required: ["attended_count", "expected_count"],
                        additionalProperties: false,
                        properties: {
                            attended_count: { bsonType: "int", minimum: 0 },
                            expected_count: { bsonType: "int", minimum: 0 },
                            attendance_percent: {
                                bsonType: ["int", "double"],
                                minimum: 0,
                                maximum: 100
                            },
                            status: {
                                bsonType: "string",
                                enum: ["not_started", "in_progress", "complete"]
                            }
                        }
                    },
                    daily_homework: {
                        bsonType: ["object", "null"],
                        required: ["completed_count", "total_count"],
                        additionalProperties: false,
                        properties: {
                            completed_count: { bsonType: "int", minimum: 0 },
                            total_count: { bsonType: "int", minimum: 0 },
                            completion_percent: {
                                bsonType: ["int", "double"],
                                minimum: 0,
                                maximum: 100
                            }
                        }
                    },
                    next_assessment: {
                        bsonType: ["object", "null"],
                        required: ["assessment_id", "subject_name", "assessment_at"],
                        additionalProperties: false,
                        properties: {
                            assessment_id: { bsonType: ["int", "long"] },
                            subject_id: { bsonType: ["int", "long", "null"] },
                            subject_name: {
                                bsonType: "string",
                                minLength: 1,
                                maxLength: 150
                            },
                            assessment_name: {
                                bsonType: ["string", "null"],
                                maxLength: 150
                            },
                            assessment_at: { bsonType: "date" }
                        }
                    },
                    readiness: {
                        bsonType: "object",
                        required: ["percent", "status", "change_percent", "comparison_period"],
                        additionalProperties: false,
                        properties: {
                            percent: { bsonType: ["int", "double"], minimum: 0, maximum: 100 },
                            status: {
                                bsonType: "string",
                                enum: ["excellent", "good", "average", "needs_attention"]
                            },
                            change_percent: { bsonType: ["int", "double"] },
                            comparison_period: { bsonType: "string", enum: ["last-week"] }
                        }
                    },
                    motivational_note: { bsonType: "string", minLength: 1, maxLength: 1000 },
                    task_streak: {
                        bsonType: ["object", "null"],
                        required: ["days", "status"],
                        additionalProperties: false,
                        properties: {
                            days: { bsonType: "int", minimum: 0 },
                            status: { bsonType: "string", enum: ["on-track", "at-risk", "broken"] }
                        }
                    },
                    task_time: {
                        bsonType: ["object", "null"],
                        additionalProperties: false,
                        properties: {
                            total_minutes: { bsonType: "int", minimum: 0 }
                        }
                    },
                    suggested_checklist_items: {
                        bsonType: ["array", "null"],
                        items: {
                            bsonType: "object",
                            required: ["item_key", "title", "completed"],
                            additionalProperties: false,
                            properties: {
                                item_key: { bsonType: "string", minLength: 1, maxLength: 80 },
                                title: { bsonType: "string", minLength: 1, maxLength: 200 },
                                source_type: {
                                    bsonType: ["string", "null"],
                                    enum: ["HOMEWORK", "OTHER", null]
                                },
                                source_id: { bsonType: ["int", "long", "null"] },
                                scheduled_time: { bsonType: ["string", "null"], maxLength: 8 },
                                estimated_minutes: { bsonType: ["int", "null"], minimum: 0 },
                                completed: { bsonType: "bool" },
                                completed_at: { bsonType: ["date", "null"] }
                            }
                        }
                    }
                }
            }
        },
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `student_compass_intelligence_daily`

- **Source:** `database/mongo/collections/002_student_compass_intelligence_daily.js`
- **Purpose:** Compass Intelligence snapshot (one document per student per calendar day)

**Indexes**

- `uq_compass_student_day` — `{ student_id: 1, as_of_date: 1 }` [unique]

**Validation script**

```javascript
db.createCollection("student_compass_intelligence_daily", {
        validator: {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "student_id",
                    "school_id",
                    "branch_id",
                    "academic_year_id",
                    "class_id",
                    "section_id",
                    "as_of_date",
                    "generated_at",
                    "content"
                ],
                additionalProperties: false,
                properties: {
                    _id: { bsonType: "objectId" },
                    student_id: { bsonType: ["int", "long"] },
                    school_id: { bsonType: ["int", "long"] },
                    branch_id: { bsonType: ["int", "long"] },
                    academic_year_id: { bsonType: ["int", "long"] },
                    class_id: { bsonType: ["int", "long"] },
                    section_id: { bsonType: ["int", "long"] },
                    as_of_date: { bsonType: "date" },
                    generated_at: { bsonType: "date" },
                    model_version: { bsonType: ["string", "null"], maxLength: 50 },
                    content: {
                        bsonType: "object",
                        required: ["for_you", "learning", "focus", "health"],
                        additionalProperties: false,
                        properties: {
                            for_you: {
                                bsonType: "object",
                                required: ["top_recommendation", "stats", "quick_suggestions"],
                                additionalProperties: false,
                                properties: {
                                    top_recommendation: {
                                        bsonType: "object",
                                        required: [
                                            "title",
                                            "body",
                                            "cta_label",
                                            "estimated_minutes",
                                            "priority",
                                            "expected_impact_percent"
                                        ],
                                        additionalProperties: false,
                                        properties: {
                                            title: { bsonType: "string", maxLength: 200 },
                                            body: { bsonType: "string", maxLength: 2000 },
                                            cta_label: { bsonType: "string", maxLength: 80 },
                                            estimated_minutes: { bsonType: "int", minimum: 0 },
                                            priority: { bsonType: "string", enum: ["high", "medium", "low"] },
                                            expected_impact_percent: { bsonType: ["int", "double"] }
                                        }
                                    },
                                    stats: {
                                        bsonType: "array",
                                        minItems: 3,
                                        maxItems: 3,
                                        items: {
                                            bsonType: "object",
                                            required: ["id", "sub_value"],
                                            additionalProperties: false,
                                            properties: {
                                                id: {
                                                    bsonType: "string",
                                                    enum: ["momentum", "attention", "strength"]
                                                },
                                                value: { bsonType: ["int", "double", "null"] },
                                                unit: { bsonType: ["string", "null"] },
                                                direction: {
                                                    bsonType: ["string", "null"],
                                                    enum: ["positive", "negative", "neutral", null]
                                                },
                                                task_count: { bsonType: ["int", "null"], minimum: 0 },
                                                sub_value: { bsonType: "string", maxLength: 300 }
                                            }
                                        }
                                    },
                                    quick_suggestions: {
                                        bsonType: "object",
                                        required: ["items"],
                                        additionalProperties: false,
                                        properties: {
                                            items: {
                                                bsonType: "array",
                                                items: {
                                                    bsonType: "object",
                                                    required: ["id", "text"],
                                                    additionalProperties: false,
                                                    properties: {
                                                        id: { bsonType: "string", maxLength: 50 },
                                                        text: { bsonType: "string", maxLength: 500 }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            },
                            learning: {
                                bsonType: "object",
                                additionalProperties: false,
                                properties: {
                                    in_progress: {
                                        bsonType: ["object", "null"],
                                        additionalProperties: false,
                                        properties: {
                                            subject: { bsonType: "string", maxLength: 150 },
                                            subject_topic: { bsonType: "string", maxLength: 200 },
                                            completed_resources: { bsonType: "int", minimum: 0 },
                                            total_resources: { bsonType: "int", minimum: 0 },
                                            performance_percent: {
                                                bsonType: ["int", "double"],
                                                minimum: 0,
                                                maximum: 100
                                            }
                                        }
                                    },
                                    metrics: {
                                        bsonType: ["array", "null"],
                                        items: {
                                            bsonType: "object",
                                            required: ["id"],
                                            additionalProperties: false,
                                            properties: {
                                                id: { bsonType: "string", maxLength: 50 },
                                                minutes: { bsonType: ["int", "null"], minimum: 0 },
                                                count: { bsonType: ["int", "null"], minimum: 0 },
                                                percent: {
                                                    bsonType: ["int", "double", "null"],
                                                    minimum: 0,
                                                    maximum: 100
                                                }
                                            }
                                        }
                                    },
                                    suggestions: {
                                        bsonType: ["array", "null"],
                                        items: {
                                            bsonType: "object",
                                            required: ["id", "label"],
                                            additionalProperties: false,
                                            properties: {
                                                id: { bsonType: "string", maxLength: 50 },
                                                label: { bsonType: "string", maxLength: 200 }
                                            }
                                        }
                                    },
                                    resources: {
                                        bsonType: ["array", "null"],
                                        items: {
                                            bsonType: "object",
                                            required: ["id", "title"],
                                            additionalProperties: false,
                                            properties: {
                                                id: { bsonType: "string", maxLength: 50 },
                                                title: { bsonType: "string", maxLength: 200 },
                                                subtitle: { bsonType: ["string", "null"], maxLength: 300 }
                                            }
                                        }
                                    }
                                }
                            },
                            focus: {
                                bsonType: "object",
                                additionalProperties: false,
                                properties: {
                                    focus_analysis: {
                                        bsonType: ["object", "null"],
                                        additionalProperties: false,
                                        properties: {
                                            focus_score: {
                                                bsonType: ["int", "double"],
                                                minimum: 0,
                                                maximum: 100
                                            },
                                            deep_focus_minutes: { bsonType: "int", minimum: 0 },
                                            distractions_detected: { bsonType: "int", minimum: 0 }
                                        }
                                    },
                                    stats: {
                                        bsonType: ["array", "null"],
                                        items: {
                                            bsonType: "object",
                                            required: ["id", "value", "unit"],
                                            additionalProperties: false,
                                            properties: {
                                                id: { bsonType: "string", maxLength: 50 },
                                                value: { bsonType: ["int", "double"] },
                                                unit: { bsonType: "string", maxLength: 30 }
                                            }
                                        }
                                    },
                                    suggestions: {
                                        bsonType: ["array", "null"],
                                        items: {
                                            bsonType: "object",
                                            required: ["id", "label"],
                                            additionalProperties: false,
                                            properties: {
                                                id: { bsonType: "string", maxLength: 50 },
                                                label: { bsonType: "string", maxLength: 200 }
                                            }
                                        }
                                    },
                                    tip: {
                                        bsonType: ["object", "null"],
                                        additionalProperties: false,
                                        properties: {
                                            text: { bsonType: "string", maxLength: 500 }
                                        }
                                    },
                                    estimated_minutes: { bsonType: ["int", "null"], minimum: 0 },
                                    daily_goal: {
                                        bsonType: ["object", "null"],
                                        additionalProperties: false,
                                        properties: {
                                            percent: {
                                                bsonType: ["int", "double"],
                                                minimum: 0,
                                                maximum: 100
                                            }
                                        }
                                    }
                                }
                            },
                            health: {
                                bsonType: "object",
                                additionalProperties: false,
                                properties: {
                                    learning_wellness: {
                                        bsonType: ["object", "null"],
                                        additionalProperties: false,
                                        properties: {
                                            score: {
                                                bsonType: ["int", "double"],
                                                minimum: 0,
                                                maximum: 100
                                            },
                                            stress: {
                                                bsonType: "string",
                                                enum: ["low", "medium", "high"]
                                            },
                                            sleep_minutes: { bsonType: "int", minimum: 0 }
                                        }
                                    },
                                    screen_time_minutes: { bsonType: ["int", "null"], minimum: 0 },
                                    breaks_taken: { bsonType: ["int", "null"], minimum: 0 },
                                    hydration_status: {
                                        bsonType: ["string", "null"],
                                        enum: ["good", "low", "poor", null]
                                    },
                                    suggestions: {
                                        bsonType: ["array", "null"],
                                        items: {
                                            bsonType: "object",
                                            required: ["id", "label"],
                                            additionalProperties: false,
                                            properties: {
                                                id: { bsonType: "string", maxLength: 50 },
                                                label: { bsonType: "string", maxLength: 200 }
                                            }
                                        }
                                    },
                                    habits: {
                                        bsonType: ["array", "null"],
                                        items: {
                                            bsonType: "object",
                                            required: ["id"],
                                            additionalProperties: false,
                                            properties: {
                                                id: { bsonType: "string", maxLength: 50 },
                                                percent: {
                                                    bsonType: ["int", "double", "null"],
                                                    minimum: 0,
                                                    maximum: 100
                                                },
                                                level: {
                                                    bsonType: ["string", "null"],
                                                    enum: ["strong", "moderate", "low", null]
                                                }
                                            }
                                        }
                                    },
                                    ai_insight: {
                                        bsonType: ["object", "null"],
                                        additionalProperties: false,
                                        properties: {
                                            text: { bsonType: "string", maxLength: 2000 }
                                        }
                                    },
                                    reminder: {
                                        bsonType: ["object", "null"],
                                        additionalProperties: false,
                                        properties: {
                                            text: { bsonType: "string", maxLength: 1000 }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        },
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `student_learning_health_daily`

- **Source:** `database/mongo/collections/003_student_learning_health_daily.js`
- **Purpose:** Overview Learning Health snapshot (one document per student per calendar day)

**Indexes**

- `uq_learning_health_student_day` — `{ student_id: 1, as_of_date: 1 }` [unique]

**Validation script**

```javascript
db.createCollection("student_learning_health_daily", {
        validator: {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "student_id",
                    "school_id",
                    "branch_id",
                    "academic_year_id",
                    "class_id",
                    "section_id",
                    "as_of_date",
                    "generated_at",
                    "overall_score",
                    "status",
                    "overall_sub_label",
                    "analyzed_by",
                    "skills"
                ],
                additionalProperties: false,
                properties: {
                    _id: { bsonType: "objectId" },
                    student_id: { bsonType: ["int", "long"] },
                    school_id: { bsonType: ["int", "long"] },
                    branch_id: { bsonType: ["int", "long"] },
                    academic_year_id: { bsonType: ["int", "long"] },
                    class_id: { bsonType: ["int", "long"] },
                    section_id: { bsonType: ["int", "long"] },
                    as_of_date: { bsonType: "date" },
                    generated_at: { bsonType: "date" },
                    model_version: { bsonType: ["string", "null"], maxLength: 50 },
                    overall_score: { bsonType: ["int", "double"], minimum: 0, maximum: 100 },
                    status: {
                        bsonType: "string",
                        enum: ["excellent", "good", "average", "needs_attention"]
                    },
                    overall_sub_label: { bsonType: "string", minLength: 1, maxLength: 120 },
                    analyzed_by: { bsonType: "string", enum: ["compass"] },
                    skills: {
                        bsonType: "array",
                        minItems: 5,
                        maxItems: 5,
                        items: {
                            bsonType: "object",
                            required: ["id", "description", "value"],
                            additionalProperties: false,
                            properties: {
                                id: {
                                    bsonType: "string",
                                    enum: [
                                        "understanding",
                                        "focus",
                                        "confidence",
                                        "application",
                                        "wellbeing"
                                    ]
                                },
                                description: { bsonType: "string", minLength: 1, maxLength: 200 },
                                value: { bsonType: ["int", "double"], minimum: 0, maximum: 100 }
                            }
                        }
                    }
                }
            }
        },
        validationLevel: "strict",
        validationAction: "error"
    });
```

## Learning Hub

### `class_subject_syllabus`

- **Source:** `database/mongo/collections/004_class_subject_syllabus.js`
- **Purpose:** Master curriculum structure and syllabus document metadata for a class + subject + academic year.

**Indexes**

- `uq_syllabus_version_scope` — `{ school_id: 1, branch_id: 1, academic_year_id: 1, class_id: 1, subject_id: 1, syllabus_version: 1 }` [unique]
- `uq_syllabus_active_scope` — `{ school_id: 1, branch_id: 1, academic_year_id: 1, class_id: 1, subject_id: 1, is_active: 1 }` [unique]
- `ix_syllabus_scope_active` — `{ school_id: 1, branch_id: 1, academic_year_id: 1, class_id: 1, subject_id: 1, is_active: 1, syllabus_version: -1 }`
- `ix_syllabus_upload_status` — `{ school_id: 1, branch_id: 1, academic_year_id: 1, upload_status: 1, is_active: 1 }`

**Validation script**

```javascript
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
```

### `learning_resource`

- **Source:** `database/mongo/collections/005_learning_resource(documets).js`
- **Purpose:** Stores learning materials associated with a topic. Resources are section-specific, so section_id is required. Supported combinations are: - VIDEO + TEACHER - NOTE + TEACHER - NOTE + COMPASS

**Validation script**

```javascript
var validator = {
    $jsonSchema: {
        bsonType: "object",
        required: [
            "resource_id",
            "school_id",
            "branch_id",
            "academic_year_id",
            "class_id",
            "section_id",
            "subject_id",
            "syllabus_version",
            "chapter_id",
            "topic_id",
            "resource_type",
            "source_type",
            "title",
            "status",
            "created_at",
            "updated_at"
        ],
        additionalProperties: false,
        properties: {
            _id: { bsonType: "objectId" },
            resource_id: { bsonType: "string", minLength: 1, maxLength: 128 },
            school_id: { bsonType: ["int", "long"], minimum: 1 },
            branch_id: { bsonType: ["int", "long"], minimum: 1 },
            academic_year_id: { bsonType: ["int", "long"], minimum: 1 },
            class_id: { bsonType: ["int", "long"], minimum: 1 },
            section_id: { bsonType: ["int", "long"], minimum: 1 },
            subject_id: { bsonType: ["int", "long"], minimum: 1 },
            syllabus_version: { bsonType: ["int", "long"], minimum: 1 },
            chapter_id: { bsonType: "string", minLength: 1, maxLength: 128 },
            topic_id: { bsonType: "string", minLength: 1, maxLength: 128 },
            resource_type: {
                bsonType: "string",
                enum: ["VIDEO", "NOTE"]
            },
            source_type: {
                bsonType: "string",
                enum: ["TEACHER", "COMPASS"]
            },
            title: { bsonType: "string", minLength: 1, maxLength: 200 },
            description: { bsonType: ["string", "null"], maxLength: 10000 },
            storage_reference: {
                bsonType: "object",
                additionalProperties: false,
                required: ["provider", "bucket", "object_key"],
                properties: {
                    provider: { bsonType: "string", enum: ["AWS_S3"] },
                    bucket: { bsonType: "string", enum: ["thinkigen"] },
                    object_key: { bsonType: "string", minLength: 1, maxLength: 2048 }
                }
            },
            duration_seconds: { bsonType: ["number", "null"], minimum: 0 },
            key_takeaways: {
                bsonType: ["array", "null"],
                maxItems: 25,
                items: { bsonType: "string", minLength: 1, maxLength: 1000 }
            },
            file_metadata: {
                bsonType: ["object", "null"],
                additionalProperties: false,
                properties: {
                    original_file_name: { bsonType: ["string", "null"], maxLength: 2000 },
                    mime_type: { bsonType: ["string", "null"], maxLength: 200 },
                    file_size_bytes: { bsonType: ["int", "long", "null"], minimum: 0 }
                }
            },
            status: {
                bsonType: "string",
                enum: ["PROCESSING", "READY", "PUBLISHED", "ARCHIVED"]
            },
            created_at: { bsonType: "date" },
            updated_at: { bsonType: "date" },
            created_by: { bsonType: ["int", "long", "null"], minimum: 1 },
            updated_by: { bsonType: ["int", "long", "null"], minimum: 1 },
            lesson_plan_id: {
                bsonType: ["int", "long", "string", "null"],
                description: "Authoritative reference to the SQL Server lesson_plan_id or MongoDB lesson_plan_documents"
            },
            timetable_period_id: {
                bsonType: ["int", "long", "null"],
                minimum: 1,
                description: "Authoritative foreign key to management_schema.timetable_period"
            },
            teacher_id: {
                bsonType: ["int", "long", "null"],
                minimum: 1,
                description: "Authoritative foreign key to teachers_schema.teacher"
            },
            period_number: {
                bsonType: ["int", "long", "null"],
                minimum: 1,
                maximum: 12,
                description: "Instructional period sequence number within the timetable day (1-12)"
            }
        },
        anyOf: [
            {
                properties: {
                    resource_type: { enum: ["VIDEO"] },
                    source_type: { enum: ["TEACHER"] },
                    duration_seconds: { bsonType: "number", minimum: 0 }
                },
                required: [
                    "description",
                    "duration_seconds",
                    "storage_reference",
                    "teacher_id",
                    "lesson_plan_id",
                    "timetable_period_id",
                    "period_number"
                ]
            },
            {
                properties: {
                    resource_type: { enum: ["NOTE"] },
                    source_type: { enum: ["TEACHER"] }
                },
                required: [
                    "storage_reference",
                    "teacher_id",
                    "lesson_plan_id",
                    "timetable_period_id",
                    "period_number"
                ]
            },
            {
                properties: {
                    resource_type: { enum: ["NOTE"] },
                    source_type: { enum: ["COMPASS"] }
                },
                required: ["storage_reference"]
            }
        ],
        allOf: [
            {
                not: {
                    properties: {
                        resource_type: { enum: ["VIDEO"] },
                        source_type: { enum: ["COMPASS"] }
                    }
                }
            }
        ]
    }
};
```

### `exam_paper`

- **Source:** `database/mongo/collections/05_exam_paper.js`
- **Purpose:** Final exam paper catalog for the Learning Hub.

**Indexes**

- `uq_exam_paper_id` — `{ exam_paper_id: 1 }` [unique]
- `ix_exam_paper_class_title` — `{ school_id: 1, branch_id: 1, academic_year_id: 1, class_id: 1, subject_id: 1, category: 1, exam_year: 1, title: 1 }`
- `ix_exam_paper_class_category` — `{ school_id: 1, branch_id: 1, academic_year_id: 1, class_id: 1, subject_id: 1, category: 1, is_active: 1 }`

**Validation script**

```javascript
var validator = {
    $jsonSchema: {
        bsonType: "object",
        required: [
            "exam_paper_id",
            "school_id",
            "branch_id",
            "academic_year_id",
            "class_id",
            "subject_id",
            "title",
            "exam_year",
            "category",
            "duration_minutes",
            "max_marks",
            "question_count",
            "storage_reference",
            "is_active",
            "created_at",
            "updated_at"
        ],
        additionalProperties: false,
        properties: {
            _id: { bsonType: "objectId" },
            exam_paper_id: { bsonType: ["int", "long"], minimum: 1 },
            school_id: { bsonType: ["int", "long"], minimum: 1 },
            branch_id: { bsonType: ["int", "long"], minimum: 1 },
            academic_year_id: { bsonType: ["int", "long"], minimum: 1 },
            class_id: { bsonType: ["int", "long"], minimum: 1 },
            subject_id: { bsonType: ["int", "long"], minimum: 1 },
            title: { bsonType: "string", minLength: 1, maxLength: 200 },
            exam_year: {
                bsonType: "string",
                pattern: "^(19|20)[0-9]{2}$"
            },
            category: {
                bsonType: "string",
                enum: ["UNIT_TEST", "MID_TERM", "PRE_FINAL", "FINAL", "BOARD", "AI_GENERATED"]
            },
            duration_minutes: { bsonType: ["int", "long"], minimum: 1, maximum: 1440 },
            max_marks: { bsonType: ["int", "long"], minimum: 1 },
            question_count: { bsonType: ["int", "long"], minimum: 1 },
            storage_reference: {
                bsonType: "object",
                additionalProperties: false,
                required: ["provider", "bucket", "object_key"],
                properties: {
                    provider: { bsonType: "string", enum: ["AWS_S3"] },
                    bucket: { bsonType: "string", enum: ["thinkigen"] },
                    object_key: { bsonType: "string", minLength: 1, maxLength: 2048 }
                }
            },
            is_active: { bsonType: "bool" },
            created_at: { bsonType: "date" },
            updated_at: { bsonType: "date" },
            created_by: { bsonType: ["int", "long", "null"], minimum: 1 },
            updated_by: { bsonType: ["int", "long", "null"], minimum: 1 }
        }
    }
};
```

### `student_learning_progress`

_Collection script not found._

## Connect

### `connect_conversation`

- **Source:** `database/mongo/collections/008_connect_conversation.js`
- **Purpose:** Conversation master for 1:1 and group communication. No message bodies or chat events are stored here.

**Validation script**

```javascript
var validator = {
    $jsonSchema: {
        bsonType: "object",
        required: [
            "conversation_id",
            "school_id",
            "branch_id",
            "conversation_type",
            "title",
            "participants",
            "is_active",
            "created_at",
            "updated_at"
        ],
        additionalProperties: false,
        properties: {
            _id: { bsonType: ["objectId", "string"] },
            conversation_id: { bsonType: "string", minLength: 1, maxLength: 80 },
            school_id: { bsonType: ["int", "long"], minimum: 1 },
            branch_id: { bsonType: ["int", "long"], minimum: 1 },
            conversation_type: { bsonType: "string", enum: ["one_to_one", "group"] },
            participant_pair_key: { bsonType: ["string", "null"], maxLength: 80 },
            title: { bsonType: "string", minLength: 1, maxLength: 200 },
            header_context: { bsonType: ["string", "null"], maxLength: 300 },
            academic_year_id: { bsonType: ["int", "long", "null"], minimum: 1 },
            class_id: { bsonType: ["int", "long", "null"], minimum: 1 },
            section_id: { bsonType: ["int", "long", "null"], minimum: 1 },
            subject_id: { bsonType: ["int", "long", "null"], minimum: 1 },
            group_type: { bsonType: ["string", "null"], enum: ["class_group", "section_group", "committee", "club", "society", null] },
            participants: {
                bsonType: "array",
                minItems: 2,
                items: {
                    bsonType: "object",
                    required: ["user_id", "participant_role"],
                    additionalProperties: false,
                    properties: {
                        user_id: { bsonType: ["int", "long"], minimum: 1 },
                        participant_role: {
                            bsonType: "string",
                            enum: ["student", "teacher", "staff", "admin", "faculty", "member", "moderator", "parent"]
                        },
                        display_name: { bsonType: ["string", "null"], maxLength: 200 }
                    }
                }
            },
            last_message_preview: { bsonType: ["string", "null"], maxLength: 500 },
            last_message_at: { bsonType: ["date", "null"] },
            last_message_sender_user_id: { bsonType: ["int", "long", "null"], minimum: 1 },
            is_active: { bsonType: "bool" },
            created_at: { bsonType: "date" },
            updated_at: { bsonType: "date" },
            created_by: { bsonType: ["int", "long", "null"], minimum: 1 },
            updated_by: { bsonType: ["int", "long", "null"], minimum: 1 }
        },
        anyOf: [
            {
                properties: {
                    conversation_type: { enum: ["one_to_one"] },
                    participant_pair_key: { bsonType: "string", minLength: 1 },
                    participants: { bsonType: "array", minItems: 2, maxItems: 2 }
                },
                required: ["participant_pair_key"]
            },
            {
                properties: {
                    conversation_type: { enum: ["group"] },
                    participant_pair_key: { bsonType: "null" },
                    participants: { bsonType: "array", minItems: 2 }
                }
            }
        ]
    }
};
```

### `connect_meeting`

- **Source:** `database/mongo/collections/009_connect_meeting.js`

**Validation script**

```javascript
var validator = {

    $jsonSchema: {

        bsonType: "object",

        required: [
            "meeting_id",
            "school_id",
            "branch_id",
            "academic_year_id",
            "title",
            "status",
            "meeting_type",
            "scheduled_at",
            "duration_minutes",
            "organizer",
            "targets",
            "is_active",
            "created_at",
            "updated_at"
        ],

        additionalProperties: false,


        /* =================================================================
           MEETING TYPE CONDITIONAL RULES
           ================================================================= */

        anyOf: [

            /* -------------------------------------------------------------
               VIRTUAL
               ------------------------------------------------------------- */

            {
                properties: {

                    meeting_type: {
                        bsonType: "string",
                        enum: [
                            "VIRTUAL"
                        ]
                    },

                    online_details: {

                        bsonType: "object",

                        required: [
                            "platform",
                            "meeting_url"
                        ],

                        additionalProperties: false,

                        properties: {

                            platform: {
                                bsonType: "string",
                                enum: [
                                    "GOOGLE_MEET"
                                ]
                            },

                            meeting_url: {
                                bsonType: "string",
                                minLength: 1,
                                maxLength: 2048
                            }
                        }
                    },

                    location: {
                        bsonType: "null"
                    },

                    room_no: {
                        bsonType: "null"
                    }
                },

                required: [
                    "online_details",
                    "location",
                    "room_no"
                ]
            },


            /* -------------------------------------------------------------
               IN PERSON
               ------------------------------------------------------------- */

            {
                properties: {

                    meeting_type: {
                        bsonType: "string",
                        enum: [
                            "IN_PERSON"
                        ]
                    },

                    online_details: {
                        bsonType: "null"
                    },

                    location: {
                        bsonType: "string",
                        minLength: 1,
                        maxLength: 200
                    },

                    room_no: {
                        bsonType: [
                            "string",
                            "null"
                        ],
                        minLength: 1,
                        maxLength: 100
                    }
                },

                required: [
                    "location",
                    "online_details"
                ]
            }
        ],


        /* =================================================================
           ROOT PROPERTIES
           ================================================================= */

        properties: {

            _id: {
                bsonType: [
                    "objectId",
                    "string"
                ]
            },

            meeting_id: {
                bsonType: [
                    "int",
                    "long"
                ],
                minimum: 1
            },

            school_id: {
                bsonType: [
                    "int",
                    "long"
                ],
                minimum: 1
            },

            branch_id: {
                bsonType: [
                    "int",
                    "long"
                ],
                minimum: 1
            },

            academic_year_id: {
                bsonType: [
                    "int",
                    "long"
                ],
                minimum: 1
            },

            title: {
                bsonType: "string",
                minLength: 1,
                maxLength: 300
            },

            status: {
                bsonType: "string",
                enum: VALID_STATUSES
            },

            meeting_type: {
                bsonType: "string",
                enum: VALID_MEETING_TYPES
            },

            scheduled_at: {
                bsonType: "date"
            },

            duration_minutes: {
                bsonType: [
                    "int",
                    "long"
                ],
                minimum: 1,
                maximum: 1440
            },


            /* =============================================================
               ORGANIZER
               ============================================================= */

            organizer: {

                bsonType: "object",

                required: [
                    "user_id",
                    "name",
                    "role",
                    "email"
                ],

                additionalProperties: false,

                properties: {

                    user_id: {
                        bsonType: [
                            "int",
                            "long"
                        ],
                        minimum: 1
                    },

                    name: {
                        bsonType: "string",
                        minLength: 1,
                        maxLength: 200
                    },

                    role: {
                        bsonType: "string",
                        enum: VALID_ROLES
                    },

                    email: {
                        bsonType: "string",
                        minLength: 1,
                        maxLength: 254
                    }
                }
            },


            /* =============================================================
               TARGETS
               ============================================================= */

            targets: {

                bsonType: "array",

                minItems: 1,

                items: {

                    bsonType: "object",

                    required: [
                        "target_type",
                        "role",
                        "user_ids"
                    ],

                    additionalProperties: false,

                    properties: {

                        target_type: {
                            bsonType: "string",
                            enum: VALID_TARGET_TYPES
                        },

                        role: {
                            bsonType: "string",
                            enum: VALID_ROLES
                        },

                        user_ids: {

                            bsonType: "array",

                            minItems: 1,

                            items: {

                                bsonType: [
                                    "int",
                                    "long"
                                ],

                                minimum: 1
                            }
                        }
                    }
                }
            },


            /* =============================================================
               AGENDA
               ============================================================= */

            agenda: {

                bsonType: [
                    "array",
                    "null"
                ],

                items: {

                    bsonType: "object",

                    required: [
                        "agenda_id",
                        "title"
                    ],

                    additionalProperties: false,

                    properties: {

                        agenda_id: {
                            bsonType: [
                                "int",
                                "long"
                            ],
                            minimum: 1
                        },

                        title: {
                            bsonType: "string",
                            minLength: 1,
                            maxLength: 300
                        }
                    }
                }
            },


            /* =============================================================
               ONLINE DETAILS
               ============================================================= */

            online_details: {

                bsonType: [
                    "object",
                    "null"
                ],

                additionalProperties: false,

                properties: {

                    platform: {
                        bsonType: "string",
                        enum: VALID_PLATFORMS
                    },

                    meeting_url: {
                        bsonType: "string",
                        minLength: 1,
                        maxLength: 2048
                    }
                }
            },


            /* =============================================================
               LOCATION
               ============================================================= */

            location: {

                bsonType: [
                    "string",
                    "null"
                ],

                minLength: 1,
                maxLength: 200
            },


            /* =============================================================
               ROOM
               ============================================================= */

            room_no: {

                bsonType: [
                    "string",
                    "null"
                ],

                minLength: 1,
                maxLength: 100
            },


            /* =============================================================
               RESOURCES
               ============================================================= */

            resources: {

                bsonType: [
                    "array",
                    "null"
                ],

                items: {

                    bsonType: "object",

                    required: [
                        "resource_id",
                        "title",
                        "resource_type"
                    ],

                    additionalProperties: false,

                    properties: {

                        resource_id: {
                            bsonType: [
                                "int",
                                "long"
                            ],
                            minimum: 1
                        },

                        title: {
                            bsonType: "string",
                            minLength: 1,
                            maxLength: 300
                        },

                        resource_type: {
                            bsonType: "string",
                            enum: VALID_RESOURCE_TYPES
                        },

                        object_key: {

                            bsonType: [
                                "string",
                                "null"
                            ],

                            minLength: 1,
                            maxLength: 2048
                        },

                        url: {

                            bsonType: [
                                "string",
                                "null"
                            ],

                            minLength: 1,
                            maxLength: 2048
                        }
                    },


                    /* -----------------------------------------------------
                       DOCUMENT / LINK CONDITIONAL RULE
                       ----------------------------------------------------- */

                    anyOf: [

                        {
                            properties: {

                                resource_type: {
                                    enum: [
                                        "document"
                                    ]
                                },

                                object_key: {
                                    bsonType: "string",
                                    minLength: 1,
                                    maxLength: 2048
                                },

                                url: {
                                    bsonType: "null"
                                }
                            },

                            required: [
                                "object_key",
                                "url"
                            ]
                        },


                        {
                            properties: {

                                resource_type: {
                                    enum: [
                                        "link"
                                    ]
                                },

                                object_key: {
                                    bsonType: "null"
                                },

                                url: {
                                    bsonType: "string",
                                    minLength: 1,
                                    maxLength: 2048
                                }
                            },

                            required: [
                                "object_key",
                                "url"
                            ]
                        }
                    ]
                }
            },


            /* =============================================================
               NOTIFICATION REMINDER
               ============================================================= */

            notification_reminder: {

                bsonType: [
                    "object",
                    "null"
                ],

                required: [
                    "enabled"
                ],

                additionalProperties: false,

                properties: {

                    enabled: {
                        bsonType: "bool"
                    },

                    minutes_before: {
                        bsonType: [
                            "int",
                            "long",
                            "null"
                        ],
                        minimum: 1
                    }
                },


                anyOf: [

                    /* -----------------------------------------------------
                       REMINDER DISABLED
                       ----------------------------------------------------- */

                    {
                        properties: {

                            enabled: {
                                bsonType: "bool",
                                enum: [
                                    false
                                ]
                            }
                        }
                    },


                    /* -----------------------------------------------------
                       REMINDER ENABLED
                       ----------------------------------------------------- */

                    {
                        properties: {

                            enabled: {
                                bsonType: "bool",
                                enum: [
                                    true
                                ]
                            },

                            minutes_before: {
                                bsonType: [
                                    "int",
                                    "long"
                                ],
                                minimum: 1
                            }
                        },

                        required: [
                            "minutes_before"
                        ]
                    }
                ]
            },


            /* =============================================================
               AUDIT
               ============================================================= */

            is_active: {
                bsonType: "bool"
            },

            created_at: {
                bsonType: "date"
            },

            updated_at: {
                bsonType: "date"
            },

            created_by: {
                bsonType: [
                    "int",
                    "long",
                    "null"
                ],
                minimum: 1
            },

            updated_by: {
                bsonType: [
                    "int",
                    "long",
                    "null"
                ],
                minimum: 1
            }
        }
    }
};
```

### `connect_community`

- **Source:** `database/mongo/collections/010_connect_community.js`
- **Purpose:** Connect → Community master (club / society / group)

**Indexes**

- `uq_connect_community_id` — `{ community_id: 1 }` [unique]
- `ix_connect_community_scope_type` — `{ school_id: 1, community_type: 1, is_active: 1 }`
- `ix_connect_community_feed` — `{ school_id: 1, branch_id: 1, is_active: 1, created_at: -1 }`

**Validation script**

```javascript
db.createCollection("connect_community", {
        validator: communityValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `connect_community_member`

- **Source:** `database/mongo/collections/011_connect_community_member.js`
- **Purpose:** Who joined which community + role

**Indexes**

- `uq_connect_community_member` — `{ community_id: 1, user_id: 1 }` [unique]
- `ix_connect_community_member_user` — `{ user_id: 1, membership_status: 1 }`
- `ix_connect_community_member_community_status` — `{ community_id: 1, membership_status: 1 }`
- `ix_connect_community_member_branch_user` — `{ school_id: 1, branch_id: 1, user_id: 1 }`

**Validation script**

```javascript
db.createCollection("connect_community_member", {
        validator: memberValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `connect_community_join_request`

- **Source:** `database/mongo/collections/012_connect_community_join_request.js`
- **Purpose:** Community join requests + invitations

**Indexes**

- `uq_connect_community_join_request_id` — `{ request_id: 1 }` [unique]
- `uq_connect_pending_membership_action` — `{ community_id: 1, user_id: 1 }` [unique]
- `ix_connect_join_request_user_status` — `{ user_id: 1, status: 1 }`
- `ix_connect_join_request_community_status` — `{ community_id: 1, status: 1 }`

**Validation script**

```javascript
db.createCollection("connect_community_join_request", {
        validator: joinRequestValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `connect_community_post`

- **Source:** `database/mongo/collections/013_connect_community_post.js`
- **Purpose:** Community feed posts (text, image, video, document/file attachments)

**Indexes**

- `uq_connect_community_post_id` — `{ post_id: 1 }` [unique]
- `ix_connect_community_post_feed` — `{ community_id: 1, created_at: -1 }`
- `ix_connect_community_post_scope_feed` — `{ school_id: 1, branch_id: 1, community_id: 1, created_at: -1 }`

**Validation script**

```javascript
db.createCollection("connect_community_post", {
        validator: postValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `connect_community_comment`

_Collection script not found._

### `connect_community_post_like`

- **Source:** `database/mongo/collections/015_connect_community_post_like.js`
- **Purpose:** Authoritative record of likes (ONE document = ONE user's like on ONE post)

**Indexes**

- `uq_connect_community_post_like` — `{ post_id: 1, user_id: 1 }` [unique]

**Validation script**

```javascript
db.createCollection("connect_community_post_like", {
        validator: likeValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `connect_community_discussion`

- **Source:** `database/mongo/collections/016_connect_community_discussion.js`
- **Purpose:** Community discussion thread master (ONE document = ONE discussion thread)

**Indexes**

- `uq_connect_community_discussion_id` — `{ discussion_id: 1 }` [unique]
- `ix_connect_community_discussion_feed` — `{ community_id: 1, created_at: -1 }`

**Validation script**

```javascript
db.createCollection("connect_community_discussion", {
        validator: discussionValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `connect_community_discussion_reply`

_Collection script not found._

### `connect_community_poll`

- **Source:** `database/mongo/collections/018_connect_community_poll.js`
- **Purpose:** Community poll master with embedded options & denormalized counters (ONE document = ONE poll)

**Indexes**

- `uq_connect_community_poll_id` — `{ poll_id: 1 }` [unique]
- `ix_connect_community_poll_feed` — `{ community_id: 1, created_at: -1 }`

**Validation script**

```javascript
db.createCollection("connect_community_poll", {
        validator: pollValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `connect_community_poll_vote`

- **Source:** `database/mongo/collections/019_connect_community_poll_vote.js`
- **Purpose:** Authoritative record of user votes (ONE document = ONE user's vote for ONE poll)

**Indexes**

- `uq_connect_community_poll_vote` — `{ poll_id: 1, user_id: 1 }` [unique]

**Validation script**

```javascript
db.createCollection("connect_community_poll_vote", {
        validator: voteValidator,
        validationLevel: "strict",
        validationAction: "error"
    });
```

## Auth

### `user_jwt_token`

- **Source:** `database/mongo/collections/020_user_jwt_token.js`
- **Purpose:** Multi-login JWT session tracking per SQL user

**Indexes**

- `uq_user_jwt_session_id` — `{ session_id: 1 }` [unique]
- `ix_user_jwt_user_status` — `{ user_id: 1, status: 1 }`
- `ix_user_jwt_user_refresh_expiry` — `{ user_id: 1, refresh_expires_at: 1 }`
- `uq_user_jwt_refresh_hash` — `{ refresh_token_hash: 1 }` [unique]
- `uq_user_jwt_access_jti` — `{ access_jti: 1 }` [unique]
- `uq_user_jwt_refresh_jti` — `{ refresh_jti: 1 }` [unique]
- `ttl_user_jwt_refresh_expires` — `{ refresh_expires_at: 1 }` [TTL]

**Validation script**

```javascript
db.createCollection("user_jwt_token", {
        validator: {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "session_id",
                    "user_id",
                    "device_id",
                    "token_family_id",
                    "access_jti",
                    "refresh_jti",
                    "refresh_token_hash",
                    "access_expires_at",
                    "refresh_expires_at",
                    "status",
                    "is_revoked",
                    "created_at",
                    "updated_at"
                ],
                additionalProperties: false,
                properties: {
                    _id: { bsonType: "objectId" },
                    session_id: { bsonType: "string", minLength: 10, maxLength: 128 },
                    user_id: { bsonType: ["int", "long"], minimum: 1 },
                    device_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    token_family_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    access_jti: { bsonType: "string", minLength: 10, maxLength: 128 },
                    refresh_jti: { bsonType: "string", minLength: 10, maxLength: 128 },
                    refresh_token_hash: { bsonType: "string", minLength: 64, maxLength: 64 },
                    access_expires_at: { bsonType: "date" },
                    refresh_expires_at: { bsonType: "date" },
                    status: { bsonType: "string", enum: ["active", "revoked", "expired"] },
                    is_revoked: { bsonType: "bool" },
                    revoked_at: { bsonType: ["date", "null"] },
                    created_at: { bsonType: "date" },
                    updated_at: { bsonType: "date" },
                    created_ip: { bsonType: ["string", "null"], maxLength: 45 },
                    user_agent: { bsonType: ["string", "null"], maxLength: 500 }
                }
            }
        },
        validationLevel: "strict",
        validationAction: "error"
    });
```

## Shared Documents

### `thinkigen_documents`

- **Source:** `database/mongo/collections/023_thinkigen_documents.js`
- **Purpose:** Central metadata registry for files stored natively in AWS S3.

**Indexes**

- `uq_thinkigen_documents_document_id` — `{ document_id: 1 }` [unique]
- `ix_thinkigen_documents_tenant_owner_status` — `{ "tenant.school_id": 1, "tenant.branch_id": 1, "owner.entity_type": 1, "owner.entity_id": 1, "lifecycle.status": 1 }`
- `ix_thinkigen_documents_tenant_owner_newest` — `{ "tenant.school_id": 1, "tenant.branch_id": 1, "owner.entity_type": 1, "owner.entity_id": 1, created_at: -1 }`
- `uq_thinkigen_documents_s3_object` — `{ "storage.provider": 1, "storage.bucket": 1, "storage.object_key": 1 }` [unique, partial]
- `uq_thinkigen_documents_student_softcopy_s3_object` — `{ "copies.softcopy.storage.provider": 1, "copies.softcopy.storage.bucket": 1, "copies.softcopy.storage.object_key": 1 }` [unique, partial]
- `ix_thinkigen_documents_communication_message` — `{ "communication.conversation_id": 1, "communication.message_id": 1, "lifecycle.status": 1, "created_at": 1 }`
- `ix_thinkigen_documents_communication_conversation` — `{ "communication.conversation_id": 1, "lifecycle.status": 1, "created_at": -1 }`
- `ix_thinkigen_documents_communication_message_id` — `{ "communication.message_id": 1, "lifecycle.status": 1 }`
- `ix_thinkigen_documents_community` — `{ "community.community_id": 1, "lifecycle.status": 1, created_at: -1 }`
- `ix_thinkigen_documents_tenant_checksum` — `{ "tenant.school_id": 1, "file.checksum_sha256": 1 }`
- `ix_thinkigen_documents_student_softcopy_checksum` — `{ "tenant.school_id": 1, "copies.softcopy.file.checksum_sha256": 1 }` [partial]
- `ix_thinkigen_documents_lifecycle_cleanup` — `{ "lifecycle.status": 1, created_at: 1 }` [partial]
- `ix_thinkigen_documents_tenant_document_no` — `{ "tenant.school_id": 1, document_no: 1 }` [partial]
- `ix_thinkigen_documents_academic_scope` — `{ "tenant.school_id": 1, "tenant.branch_id": 1, "tenant.academic_year_id": 1, "academic_scope.class_id": 1, "academic_scope.section_id": 1, "owner.entity_type": 1, "lifecycle.status": 1 }` [partial]

**Validation script**

```javascript
var validator = {
    $and: [
        {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "document_id",
                    "tenant",
                    "owner",
                    "classification",
                    "security",
                    "lifecycle",
                    "uploaded_by",
                    "created_at",
                    "updated_at"
                ],
                additionalProperties: false,
                properties: {
                    // ============================================================
                    // MONGODB FIELD: _id
                    // PURPOSE: Internal MongoDB primary key; never expose as the API document ID.
                    // DATA TYPE: ObjectId | REQUIRED BY MONGODB | OWNER: MongoDB
                    // ============================================================
                    _id: { bsonType: "objectId" },
                    // ============================================================
                    // MONGODB FIELD: document_id
                    // PURPOSE: Immutable, globally unique application identifier used by APIs and logs.
                    // DATA TYPE: String | REQUIRED | EXAMPLE: "DOC-ANN-000001"
                    // OWNER: FastAPI generates it; MongoDB enforces uniqueness.
                    // ============================================================
                    document_id: {
                        bsonType: "string",
                        pattern: "^DOC-[A-Z0-9]+(?:-[A-Z0-9]+)*$",
                        minLength: 7,
                        maxLength: 128
                    },
                    // ============================================================
                    // MONGODB FIELD: document_no
                    // PURPOSE: Optional Admin/Certificate/Reference document number.
                    // DATA TYPE: String | NULLABLE | EXAMPLE: "DOC-STU-2026-0001"
                    // ============================================================
                    document_no: {
                        bsonType: ["string", "null"],
                        maxLength: 128
                    },
                    // ============================================================
                    // THINKIGEN SCOPE: All document-owning tabs
                    // MONGODB FIELD: tenant
                    // PURPOSE: Identifies the school and optional branch/academic-year scope.
                    // DATA TYPE: Object | REQUIRED | OWNER: SQL Server is authoritative.
                    // Tenant IDs accept BSON Int32 or Int64 (SQL BIGINT); FastAPI enforces isolation.
                    // ============================================================
                    tenant: {
                        bsonType: "object",
                        required: ["school_id"],
                        additionalProperties: false,
                        properties: {
                            // SQL ENTITY: school | SQL COLUMN: school_id
                            // PURPOSE: Required school owner of the metadata record.
                            school_id: { bsonType: ["int", "long"], minimum: 1 },
                            // SQL ENTITY: branch | SQL COLUMN: branch_id | NULLABLE: Yes
                            // PURPOSE: Optional branch scope; null means school-level scope.
                            branch_id: { bsonType: ["int", "long", "null"], minimum: 1 },
                            // SQL ENTITY: academic year | SQL COLUMN: academic_year_id | NULLABLE: Yes
                            // PURPOSE: Optional academic-year scope for year-independent documents.
                            academic_year_id: { bsonType: ["int", "long", "null"], minimum: 1 }
                        }
                    },
                    // ============================================================
                    // THINKIGEN TAB: Student
                    // MONGODB FIELD: academic_scope
                    // PURPOSE: Optional context for student-owned academic documents.
                    // ============================================================
                    academic_scope: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                additionalProperties: false,
                                properties: {
                                    class_id: { bsonType: ["int", "long", "null"], minimum: 1 },
                                    section_id: { bsonType: ["int", "long", "null"], minimum: 1 }
                                }
                            }
                        ]
                    },
                    // ============================================================
                    // THINKIGEN TAB: Student, Announcements, Assignments, Homework,
                    //               Student Leave, Grievance, Connect Communication
                    // MONGODB FIELD: owner
                    // PURPOSE: Points to the exact SQL business entity owning this file.
                    // MongoDB does not enforce a foreign key; FastAPI validates SQL ownership.
                    // ============================================================
                    owner: {
                        bsonType: "object",
                        required: ["entity_type", "entity_id"],
                        additionalProperties: false,
                        properties: {
                            // EXAMPLES: "STUDENT", "TEACHER", "ADMIN", "MANAGEMENT", "FINANCE", "TRANSPORT",
                            //           "PRINCIPAL", "VICE_PRINCIPAL", "LIBRARY", "ANNOUNCEMENT", "ASSIGNMENT",
                            //           "HOMEWORK", "LEAVE", "GRIEVANCE", "COMMUNICATION", "COMMUNITY_POST",
                            //           "TEACHER_LEAVE_APPLICATION", "TEACHER_GRIEVANCE"
                            // NOTE: Non-teaching staff entity types ("ADMIN", "MANAGEMENT", "FINANCE",
                            //       "TRANSPORT", "PRINCIPAL", "VICE_PRINCIPAL", "LIBRARY") use
                            //       management_schema.management_staff.management_staff_id as owner.entity_id
                            //       (transport_schema.staff.management_staff_id shares the same ID 1:1).
                            entity_type: {
                                bsonType: "string",
                                enum: [
                                    "STUDENT",
                                    "TEACHER",
                                    "ADMIN",
                                    "MANAGEMENT",
                                    "FINANCE",
                                    "TRANSPORT",
                                    "PRINCIPAL",
                                    "VICE_PRINCIPAL",
                                    "LIBRARY",
                                    "ANNOUNCEMENT",
                                    "ASSIGNMENT",
                                    "HOMEWORK",
                                    "LEAVE",
                                    "GRIEVANCE",
                                    "COMMUNICATION",
                                    "COMMUNITY_POST",
                                    "TEACHER_LEAVE_APPLICATION",
                                    "TEACHER_GRIEVANCE"
                                ]
                            },
                            // PURPOSE: Owning business entity identifier | REQUIRED.
                            // Non-teaching staff roles ("ADMIN", "MANAGEMENT", "FINANCE", "TRANSPORT",
                            // "PRINCIPAL", "VICE_PRINCIPAL", "LIBRARY") reference management_staff_id.
                            // Supports BSON Int32, BSON Int64, or an application-generated category-prefixed string.
                            entity_id: {
                                oneOf: [
                                    {
                                        bsonType: ["int", "long"],
                                        minimum: 1
                                    },
                                    {
                                        bsonType: "string",
                                        minLength: 1,
                                        maxLength: 128,
                                        pattern: "^[A-Za-z0-9_-]+$"
                                    }
                                ]
                            }
                        }
                    },
                    // ============================================================
                    // THINKIGEN FIELD: Module-specific file classification
                    // MONGODB FIELD: classification
                    // PURPOSE: Describes the business meaning of the file.
                    // No classification.module exists; owner.entity_type is authoritative.
                    // Categories are validated by FastAPI per owning module, not globally here.
                    // ============================================================
                    classification: {
                        bsonType: "object",
                        required: ["category", "attachment_type"],
                        additionalProperties: false,
                        properties: {
                            // PURPOSE: Primary module-specific category | REQUIRED | EXAMPLE: "COMMUNICATION".
                            category: {
                                bsonType: "string",
                                enum: [
                                    "STUDENT_DOCUMENT",
                                    "TEACHER_DOCUMENT",
                                    "ADMIN_DOCUMENT",
                                    "MANAGEMENT_DOCUMENT",
                                    "FINANCE_DOCUMENT",
                                    "TRANSPORT_DOCUMENT",
                                    "PRINCIPAL_DOCUMENT",
                                    "VICE_PRINCIPAL_DOCUMENT",
                                    "LIBRARY_DOCUMENT",
                                    "ANNOUNCEMENT",
                                    "ASSIGNMENT",
                                    "HOMEWORK",
                                    "STUDENT_LEAVE",
                                    "GRIEVANCE",
                                    "COMMUNICATION",
                                    "COMMUNITY",
                                    "TEACHER_LEAVE",
                                    "TEACHER_GRIEVANCE"
                                ]
                            },
                            // PURPOSE: Optional module-specific refinement | NULLABLE | EXAMPLE: "CHAT_ATTACHMENT".
                            sub_category: { bsonType: ["string", "null"], maxLength: 100 },
                            attachment_type: {
                                // PURPOSE: Functional role of the file | REQUIRED.
                                // ALLOWED: ATTACHMENT, EVIDENCE, SUPPORTING_DOCUMENT, CERTIFICATE,
                                //          PROFILE_IMAGE, REFERENCE, RESOURCE, MEDIA.
                                bsonType: "string",
                                enum: [
                                    "ATTACHMENT",
                                    "EVIDENCE",
                                    "SUPPORTING_DOCUMENT",
                                    "CERTIFICATE",
                                    "PROFILE_IMAGE",
                                    "REFERENCE",
                                    "RESOURCE",
                                    "MEDIA"
                                ]
                            }
                        }
                    },
                    // ============================================================
                    // THINKIGEN TAB: Connect Communication (1:1 and Group Chat Attachments)
                    // MONGODB FIELD: communication
                    // PURPOSE: Links file metadata to Connect conversation and message history (Parquet).
                    // ============================================================
                    communication: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: [
                                    "conversation_id",
                                    "message_id",
                                    "sender_user_id"
                                ],
                                additionalProperties: false,
                                properties: {
                                    conversation_id: {
                                        bsonType: "string",
                                        minLength: 1,
                                        maxLength: 128
                                    },
                                    message_id: {
                                        bsonType: "string",
                                        minLength: 1,
                                        maxLength: 128
                                    },
                                    sender_user_id: {
                                        bsonType: ["int", "long"],
                                        minimum: 1
                                    }
                                }
                            }
                        ]
                    },
                    // ============================================================
                    // THINKIGEN TAB: Connect Community
                    // MONGODB FIELD: community
                    // PURPOSE: Links file metadata to a specific community group/branch.
                    // ============================================================
                    community: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["community_id"],
                                additionalProperties: false,
                                properties: {
                                    community_id: {
                                        bsonType: ["int", "long"],
                                        minimum: 1
                                    }
                                }
                            }
                        ]
                    },
                    // ============================================================
                    // MONGODB FIELD: file
                    // PURPOSE: Describes the bytes stored in object storage.
                    // MongoDB stores metadata only; it never stores the binary payload.
                    // ============================================================
                    file: {
                        bsonType: "object",
                        required: [
                            "original_name",
                            "extension",
                            "mime_type",
                            "size_bytes"
                        ],
                        additionalProperties: false,
                        properties: {
                            // PURPOSE: User-provided name retained for display/audit; never a Blob/S3 key.
                            original_name: { bsonType: "string", minLength: 1, maxLength: 255 },
                            // PURPOSE: Lowercase extension validated by FastAPI against file content.
                            extension: {
                                bsonType: "string",
                                pattern: "^\\.?[a-zA-Z0-9]{1,15}$"
                            },
                            // PURPOSE: Server-detected/validated media type; do not trust client input.
                            mime_type: {
                                bsonType: "string",
                                pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                                minLength: 3,
                                maxLength: 200
                            },
                            // PURPOSE: Actual byte length; must be greater than zero.
                            size_bytes: { bsonType: ["int", "long"], minimum: 1 },
                            // PURPOSE: Optional SHA-256 of actual file bytes; validated when non-null.
                            checksum_sha256: {
                                oneOf: [
                                    { bsonType: "null" },
                                    { bsonType: "string", pattern: "^[a-fA-F0-9]{64}$" }
                                ]
                            }
                        }
                    },
                    // ============================================================
                    // THINKIGEN TAB: Admin / Student Documents
                    // MONGODB FIELD: details
                    // PURPOSE: Optional module/admin-specific metadata payload or summary text
                    //          (e.g., verification info, remarks, issue/expiry metadata).
                    // ============================================================
                    details: {
                        oneOf: [
                            { bsonType: "null" },
                            { bsonType: "string", maxLength: 5000 },
                            {
                                bsonType: "object",
                                additionalProperties: true
                            }
                        ]
                    },
                    // ============================================================
                    // STORAGE OWNER: AWS S3
                    // MONGODB FIELD: storage
                    // PURPOSE: Stable physical reference; no binary, permanent URL, presigned URL, or credential.
                    // ============================================================
                    storage: {
                        bsonType: "object",
                        required: ["provider", "bucket", "object_key"],
                        additionalProperties: false,
                        properties: {
                            // ALLOWED: AWS_S3 | REQUIRED
                            provider: {
                                bsonType: "string",
                                enum: ["AWS_S3"]
                            },
                            // PURPOSE: Private AWS S3 bucket name, not a URL.
                            bucket: {
                                bsonType: "string",
                                minLength: 1,
                                maxLength: 255
                            },
                            // PURPOSE: Stable object path generated by FastAPI; never a presigned URL.
                            object_key: {
                                bsonType: "string",
                                minLength: 1,
                                maxLength: 2048
                            },
                            // PURPOSE: Optional provider object version identifier.
                            version_id: {
                                bsonType: ["string", "null"],
                                minLength: 1,
                                maxLength: 512
                            }
                        }
                    },
                    // ============================================================
                    // THINKIGEN TAB: Student Documents Only (Softcopy & Hardcopy)
                    // MONGODB FIELD: copies
                    // PURPOSE: Tracks independent digital softcopy (AWS S3) and physical
                    //          hardcopy submission status strictly for owner.entity_type === "STUDENT".
                    // ============================================================
                    copies: {
                        bsonType: "object",
                        required: ["softcopy", "hardcopy"],
                        additionalProperties: false,
                        properties: {
                            softcopy: {
                                oneOf: [
                                    { bsonType: "null" },
                                    {
                                        bsonType: "object",
                                        required: ["status", "file", "storage"],
                                        additionalProperties: false,
                                        properties: {
                                            status: {
                                                bsonType: "string",
                                                enum: ["AVAILABLE", "MISSING", "PROCESSING", "FAILED"]
                                            },
                                            file: {
                                                bsonType: "object",
                                                required: [
                                                    "original_name",
                                                    "extension",
                                                    "mime_type",
                                                    "size_bytes"
                                                ],
                                                additionalProperties: false,
                                                properties: {
                                                    original_name: { bsonType: "string", minLength: 1, maxLength: 255 },
                                                    extension: {
                                                        bsonType: "string",
                                                        pattern: "^\\.?[a-zA-Z0-9]{1,15}$"
                                                    },
                                                    mime_type: {
                                                        bsonType: "string",
                                                        pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                                                        minLength: 3,
                                                        maxLength: 200
                                                    },
                                                    size_bytes: { bsonType: ["int", "long"], minimum: 1 },
                                                    checksum_sha256: {
                                                        oneOf: [
                                                            { bsonType: "null" },
                                                            { bsonType: "string", pattern: "^[a-fA-F0-9]{64}$" }
                                                        ]
                                                    }
                                                }
                                            },
                                            storage: {
                                                bsonType: "object",
                                                required: ["provider", "bucket", "object_key"],
                                                additionalProperties: false,
                                                properties: {
                                                    provider: {
                                                        bsonType: "string",
                                                        enum: ["AWS_S3"]
                                                    },
                                                    bucket: {
                                                        bsonType: "string",
                                                        minLength: 1,
                                                        maxLength: 255
                                                    },
                                                    object_key: {
                                                        bsonType: "string",
                                                        minLength: 1,
                                                        maxLength: 2048
                                                    },
                                                    version_id: {
                                                        bsonType: ["string", "null"],
                                                        minLength: 1,
                                                        maxLength: 512
                                                    }
                                                }
                                            }
                                        }
                                    }
                                ]
                            },
                            hardcopy: {
                                bsonType: "object",
                                required: ["status"],
                                additionalProperties: false,
                                properties: {
                                    status: {
                                        bsonType: "string",
                                        enum: ["SUBMITTED", "NOT_SUBMITTED"]
                                    }
                                }
                            }
                        }
                    },
                    // ============================================================
                    // THINKIGEN TAB: Admin / Student Documents
                    // MONGODB FIELD: previous_versions
                    // PURPOSE: Optional history of prior uploaded versions when a document is replaced.
                    // ============================================================
                    previous_versions: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "array",
                                items: {
                                    bsonType: "object",
                                    additionalProperties: true
                                }
                            }
                        ]
                    },
                    // ============================================================
                    // MONGODB FIELD: security
                    // PURPOSE: Metadata visibility hint; FastAPI still performs authorization.
                    // No per-document encryption metadata is stored.
                    // ============================================================
                    security: {
                        bsonType: "object",
                        required: ["visibility"],
                        additionalProperties: false,
                        properties: {
                            // ALLOWED: PRIVATE, RESTRICTED, PUBLIC. PUBLIC never bypasses FastAPI rules.
                            visibility: { bsonType: "string", enum: ["PRIVATE", "RESTRICTED", "PUBLIC"] }
                        }
                    },
                    // ============================================================
                    // MONGODB FIELD: lifecycle
                    // PURPOSE: Upload, serving, quarantine, and soft-delete state.
                    // FastAPI transitions state idempotently; deleted metadata is retained for audit.
                    // ============================================================
                    lifecycle: {
                        bsonType: "object",
                        required: ["status"],
                        additionalProperties: false,
                        properties: {
                            status: {
                                // ALLOWED: UPLOADING, ACTIVE, FAILED, DELETED, QUARANTINED.
                                bsonType: "string",
                                enum: ["UPLOADING", "ACTIVE", "FAILED", "DELETED", "QUARANTINED"]
                            },
                            // SQL FIELD: deletion timestamp | BSON Date UTC | NULLABLE.
                            deleted_at: { bsonType: ["date", "null"] },
                            // SQL FIELD: deleting user BIGINT | BSON Int32/Int64 | NULLABLE.
                            deleted_by: { bsonType: ["int", "long", "null"], minimum: 1 }
                        }
                    },
                    // ============================================================
                    // SQL ENTITY: security_schema.users
                    // MONGODB FIELD: uploaded_by
                    // PURPOSE: Records the SQL user who initiated upload; no user profile is copied.
                    // ============================================================
                    uploaded_by: { bsonType: ["int", "long"], minimum: 1 },
                    // MONGODB FIELD: uploaded_by_name
                    // PURPOSE: Optional denormalized display name of the uploader user/admin.
                    // ============================================================
                    uploaded_by_name: { bsonType: ["string", "null"], maxLength: 200 },
                    // SQL ENTITY: security_schema.users | SQL FIELD: user_id BIGINT | NULLABLE.
                    // PURPOSE: Records the user who last modified metadata.
                    updated_by: { bsonType: ["int", "long", "null"], minimum: 1 },
                    // ============================================================
                    // STORAGE OWNER: AWS S3
                    // MONGODB FIELD: preview
                    // PURPOSE: Optional pointer to preview bytes; preview binaries never enter MongoDB.
                    // ============================================================
                    preview: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["available", "object_key", "mime_type"],
                                additionalProperties: false,
                                properties: {
                                    // PURPOSE: Whether the preview object is available in storage.
                                    available: { bsonType: "bool", enum: [true] },
                                    // PURPOSE: Stable preview object key, never a URL.
                                    object_key: { bsonType: "string", minLength: 1, maxLength: 2048 },
                                    // PURPOSE: MIME type of the preview object.
                                    mime_type: {
                                        bsonType: "string",
                                        pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                                        minLength: 3,
                                        maxLength: 200
                                    }
                                }
                            }
                        ]
                    },
                    // ============================================================
                    // MONGODB FIELD: processing
                    // PURPOSE: Optional asynchronous processing state for scanning, OCR, or previews.
                    // ============================================================
                    processing: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["status"],
                                additionalProperties: false,
                                properties: {
                                    status: {
                                        bsonType: "string",
                                        enum: ["NOT_REQUIRED", "PENDING", "PROCESSING", "COMPLETED", "FAILED"]
                                    },
                                    processed_at: { bsonType: ["date", "null"] },
                                    processor_version: { bsonType: ["string", "null"], maxLength: 100 },
                                    error_code: { bsonType: ["string", "null"], maxLength: 100 }
                                }
                            }
                        ]
                    },
                    // ============================================================
                    // MONGODB FIELD: storage_cleanup
                    // PURPOSE: Optional retry state for asynchronous object deletion/archive.
                    // Use only when the backend implements cleanup workers.
                    // ============================================================
                    storage_cleanup: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["status", "attempts"],
                                additionalProperties: false,
                                properties: {
                                    status: { bsonType: "string", enum: ["PENDING", "COMPLETED", "FAILED"] },
                                    attempts: { bsonType: ["int", "long"], minimum: 0 },
                                    last_attempt_at: { bsonType: ["date", "null"] },
                                    last_error: { bsonType: ["string", "null"], maxLength: 2000 }
                                }
                            }
                        ]
                    },
                    // BSON Date UTC; server-managed creation time, never trusted from the client.
                    created_at: { bsonType: "date" },
                    // BSON Date UTC; updated on every metadata modification.
                    updated_at: { bsonType: "date" }
                }
            }
        },
        {
            $or: [
                { "owner.entity_type": "STUDENT", "classification.category": "STUDENT_DOCUMENT" },
                { "owner.entity_type": "TEACHER", "classification.category": "TEACHER_DOCUMENT" },
                { "owner.entity_type": "ADMIN", "classification.category": "ADMIN_DOCUMENT" },
                { "owner.entity_type": "MANAGEMENT", "classification.category": "MANAGEMENT_DOCUMENT" },
                { "owner.entity_type": "FINANCE", "classification.category": "FINANCE_DOCUMENT" },
                { "owner.entity_type": "TRANSPORT", "classification.category": "TRANSPORT_DOCUMENT" },
                { "owner.entity_type": "PRINCIPAL", "classification.category": "PRINCIPAL_DOCUMENT" },
                { "owner.entity_type": "VICE_PRINCIPAL", "classification.category": "VICE_PRINCIPAL_DOCUMENT" },
                { "owner.entity_type": "LIBRARY", "classification.category": "LIBRARY_DOCUMENT" },
                { "owner.entity_type": "ANNOUNCEMENT", "classification.category": "ANNOUNCEMENT" },
                { "owner.entity_type": "ASSIGNMENT", "classification.category": "ASSIGNMENT" },
                { "owner.entity_type": "HOMEWORK", "classification.category": "HOMEWORK" },
                { "owner.entity_type": "LEAVE", "classification.category": "STUDENT_LEAVE" },
                { "owner.entity_type": "GRIEVANCE", "classification.category": "GRIEVANCE" },
                { "owner.entity_type": "COMMUNICATION", "classification.category": "COMMUNICATION" },
                { "owner.entity_type": "COMMUNITY_POST", "classification.category": "COMMUNITY" },
                {
                    "owner.entity_type": "TEACHER_LEAVE_APPLICATION",
                    "classification.category": "TEACHER_LEAVE",
                    "classification.attachment_type": "SUPPORTING_DOCUMENT"
                },
                {
                    "owner.entity_type": "TEACHER_GRIEVANCE",
                    "classification.category": "TEACHER_GRIEVANCE",
                    "classification.attachment_type": "EVIDENCE"
                }
            ]
        },
        {
            $or: [
                {
                    "owner.entity_type": { $ne: "STUDENT" },
                    "file": { $type: "object" },
                    "storage.provider": "AWS_S3",
                    "storage.bucket": { $type: "string" }
                },
                {
                    "owner.entity_type": "STUDENT",
                    "copies": { $type: "object" }
                }
            ]
        },
        {
            $or: [
                { "owner.entity_type": "STUDENT" },
                { "copies": { $exists: false } }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "STUDENT" } },
                { "file": { $exists: false }, "storage": { $exists: false } }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "STUDENT" } },
                {
                    "lifecycle.status": "UPLOADING",
                    "copies.softcopy.status": "PROCESSING",
                    "copies.hardcopy.status": "NOT_SUBMITTED"
                },
                {
                    "lifecycle.status": "ACTIVE",
                    "copies.softcopy.status": "AVAILABLE"
                },
                {
                    "lifecycle.status": { $ne: "UPLOADING" },
                    "copies.softcopy.status": "AVAILABLE"
                },
                { "copies.hardcopy.status": "SUBMITTED" }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "STUDENT" } },
                { "copies.softcopy": null },
                {
                    "copies.softcopy.storage.provider": "AWS_S3",
                    "copies.softcopy.storage.bucket": { $type: "string" }
                }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "COMMUNICATION" } },
                { "communication": { $type: "object" } }
            ]
        },
        {
            $or: [
                { "owner.entity_type": { $ne: "COMMUNITY_POST" } },
                { "community": { $type: "object" } }
            ]
        },
        {
            $or: [
                {
                    "lifecycle.status": { $ne: "DELETED" },
                    "lifecycle.deleted_at": null,
                    "lifecycle.deleted_by": null
                },
                {
                    "lifecycle.status": "DELETED",
                    "lifecycle.deleted_at": { $type: "date" },
                    "lifecycle.deleted_by": { $type: ["int", "long"] }
                }
            ]
        }
    ]
};
```

## Career Explorer

### `career_industries`

- **Source:** `database/mongo/collections/025_career_explorer.js`
- **Purpose:** Career Explorer domain storing industry categories, key sectors, skills used, and detailed career paths matching UI.

**Indexes**

- `uq_career_industry_id` — `{ industry_id: 1 }` [unique]

**Validation script**

```javascript
db.createCollection("career_industries", {
        validator: {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "industry_id",
                    "industry_name",
                    "summary",
                    "about_industry",
                    "why_explore",
                    "key_sectors",
                    "skills_used",
                    "relevant_subjects",
                    "related_industries",
                    "career_path_ids"
                ],
                additionalProperties: false,
                properties: {
                    _id: { bsonType: "objectId" },
                    industry_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    industry_name: { bsonType: "string", minLength: 1, maxLength: 150 },
                    summary: { bsonType: "string" },
                    about_industry: { bsonType: "string" },
                    why_explore: {
                        bsonType: "array",
                        items: {
                            bsonType: "object",
                            required: ["title", "description"],
                            properties: {
                                title: { bsonType: "string" },
                                description: { bsonType: "string" }
                            }
                        }
                    },
                    key_sectors: {
                        bsonType: "array",
                        items: {
                            bsonType: "object",
                            required: ["sector_id", "title", "description"],
                            properties: {
                                sector_id: { bsonType: "string" },
                                title: { bsonType: "string" },
                                description: { bsonType: "string" }
                            }
                        }
                    },
                    skills_used: {
                        bsonType: "object",
                        required: ["technical", "transferable"],
                        properties: {
                            technical: { bsonType: "array", items: { bsonType: "string" } },
                            transferable: { bsonType: "array", items: { bsonType: "string" } }
                        }
                    },
                    relevant_subjects: { bsonType: "array", items: { bsonType: "string" } },
                    related_industries: {
                        bsonType: "array",
                        items: {
                            bsonType: "object",
                            required: ["industry_id", "industry_name"],
                            properties: {
                                industry_id: { bsonType: "string" },
                                industry_name: { bsonType: "string" }
                            }
                        }
                    },
                    career_path_ids: { bsonType: "array", items: { bsonType: "string" } },
                    created_at: { bsonType: "date" },
                    updated_at: { bsonType: "date" }
                }
            }
        },
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `career_paths`

- **Source:** `database/mongo/collections/025_career_explorer.js`
- **Purpose:** Career Explorer domain storing industry categories, key sectors, skills used, and detailed career paths matching UI.

**Indexes**

- `uq_career_path_id` — `{ career_id: 1 }` [unique]
- `ix_career_path_industry` — `{ industry_id: 1, title: 1 }`

**Validation script**

```javascript
db.createCollection("career_paths", {
        validator: {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "career_id",
                    "industry_id",
                    "industry_name",
                    "category",
                    "title",
                    "subtitle",
                    "about_role",
                    "what_it_involves",
                    "where_it_can_lead",
                    "skills_used",
                    "relevant_subjects"
                ],
                additionalProperties: false,
                properties: {
                    _id: { bsonType: "objectId" },
                    career_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    industry_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    industry_name: { bsonType: "string", minLength: 1, maxLength: 150 },
                    category: { bsonType: "string", minLength: 1, maxLength: 100 },
                    title: { bsonType: "string", minLength: 1, maxLength: 150 },
                    subtitle: { bsonType: "string" },
                    about_role: { bsonType: "string" },
                    what_it_involves: {
                        bsonType: "array",
                        items: { bsonType: "string" }
                    },
                    where_it_can_lead: {
                        bsonType: "array",
                        items: { bsonType: "string" }
                    },
                    skills_used: {
                        bsonType: "object",
                        required: ["technical", "transferable"],
                        properties: {
                            technical: { bsonType: "array", items: { bsonType: "string" } },
                            transferable: { bsonType: "array", items: { bsonType: "string" } }
                        }
                    },
                    relevant_subjects: { bsonType: "array", items: { bsonType: "string" } },
                    match_tag: { bsonType: ["string", "null"] },
                    connected_subjects_tag: { bsonType: ["string", "null"] },
                    created_at: { bsonType: "date" },
                    updated_at: { bsonType: "date" }
                }
            }
        },
        validationLevel: "strict",
        validationAction: "error"
    });
```

## Other

### `024_connect_community_production_hardening`

- **Source:** `database/mongo/collections/024_connect_community_production_hardening.js`

**Validation script**

```javascript
// validator not found for 024_connect_community_production_hardening
```

### `connect_conversation_user_state`

- **Source:** `database/mongo/collections/020_connect_conversation_user_state.js`
- **Purpose:** Per-user visibility/state for messages in a shared conversation. This collection stores state that cannot live at conversation level because deletion visibility and read status are user-specific.

**Validation script**

```javascript
var validator = {
    $jsonSchema: {
        bsonType: "object",
        required: [
            "conversation_id",
            "user_id",
            "deleted_at",
            "last_read_at",
            "created_at",
            "updated_at"
        ],
        additionalProperties: false,
        properties: {
            _id: { bsonType: ["objectId", "string"] },
            conversation_id: { bsonType: "string", minLength: 1, maxLength: 80 },
            user_id: { bsonType: ["int", "long"], minimum: 1 },
            deleted_at: { bsonType: ["date", "null"] },
            last_read_at: { bsonType: ["date", "null"] },
            created_at: { bsonType: "date" },
            updated_at: { bsonType: "date" }
        }
    }
};
```

### `course_progress`

- **Source:** `database/mongo/collections/021_course_progress.js`
- **Purpose:** Teacher-controlled section-level course completion percentage.

**Indexes**

- `uq_course_progress_identity` — `{ school_id: 1, branch_id: 1, academic_year_id: 1, class_id: 1, section_id: 1, subject_id: 1, syllabus_version: 1, progress_date: 1 }` [unique]
- `ix_course_progress_scope_date` — `{ school_id: 1, branch_id: 1, academic_year_id: 1, class_id: 1, section_id: 1, subject_id: 1, progress_date: -1 }`

**Validation script**

```javascript
db.createCollection("course_progress", {
        validator: {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "progress_id",
                    "school_id",
                    "branch_id",
                    "academic_year_id",
                    "class_id",
                    "section_id",
                    "subject_id",
                    "syllabus_version",
                    "progress_percentage",
                    "progress_date",
                    "created_at",
                    "updated_at"
                ],
                additionalProperties: false,
                properties: {
                    _id: { bsonType: "objectId" },
                    progress_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    school_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    branch_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    academic_year_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    class_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    section_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    subject_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    syllabus_version: { bsonType: "int", minimum: 1 },
                    progress_percentage: { bsonType: "double", minimum: 0, maximum: 100 },
                    progress_date: { bsonType: "date" },
                    timetable_id: { bsonType: ["string", "null"], maxLength: 128 },
                    created_at: { bsonType: "date" },
                    updated_at: { bsonType: "date" },
                    created_by: { bsonType: ["string", "null"], maxLength: 128 },
                    updated_by: { bsonType: ["string", "null"], maxLength: 128 }
                }
            }
        },
        validationLevel: "strict",
        validationAction: "error"
    });
```

### `lesson_plan_documents`

- **Source:** `database/mongo/collections/028_lesson_plan_documents.js`

**Validation script**

```javascript
var validator = {
    $and: [
        {
            $jsonSchema: {
                bsonType: "object",
                required: [
                    "document_id",
                    "tenant",
                    "lesson_plan",
                    "academic_scope",
                    "owner",
                    "classification",
                    "file",
                    "storage",
                    "security",
                    "lifecycle",
                    "uploaded_by",
                    "created_at",
                    "updated_at"
                ],
                additionalProperties: false,
                properties: {
                    // ============================================================
                    // MONGODB FIELD: _id
                    // PURPOSE: Internal MongoDB primary key; never expose as public identifier.
                    // DATA TYPE: ObjectId | OWNER: MongoDB
                    // ============================================================
                    _id: { bsonType: "objectId" },

                    // ============================================================
                    // MONGODB FIELD: document_id
                    // PURPOSE: Immutable, globally unique application identifier.
                    // FORMAT: "DOC-LP-{YEAR}-{HEX/SEQ}" (e.g., "DOC-LP-2026-000001")
                    // ============================================================
                    document_id: {
                        bsonType: "string",
                        pattern: "^DOC-LP-[A-Z0-9]+(?:-[A-Z0-9]+)*$",
                        minLength: 10,
                        maxLength: 128
                    },

                    // ============================================================
                    // TENANT SCOPE: School, Branch, and Academic Year
                    // PURPOSE: Enforces strict multi-tenant isolation.
                    // OWNER: SQL Server authoritative primary keys.
                    // ============================================================
                    tenant: {
                        bsonType: "object",
                        required: ["school_id", "branch_id", "academic_year_id"],
                        additionalProperties: false,
                        properties: {
                            school_id: { bsonType: ["int", "long"], minimum: 1 },
                            branch_id: { bsonType: ["int", "long"], minimum: 1 },
                            academic_year_id: { bsonType: ["int", "long"], minimum: 1 }
                        }
                    },

                    // ============================================================
                    // LESSON PLAN REFERENCE
                    // PURPOSE: Relational binding to the authoritative SQL lesson plan
                    //          and the teacher authoring it.
                    // ============================================================
                    lesson_plan: {
                        bsonType: "object",
                        required: ["lesson_plan_id", "teacher_id"],
                        additionalProperties: false,
                        properties: {
                            lesson_plan_id: {
                                oneOf: [
                                    { bsonType: ["int", "long"], minimum: 1 },
                                    {
                                        bsonType: "string",
                                        minLength: 1,
                                        maxLength: 128,
                                        pattern: "^[A-Za-z0-9_-]+$"
                                    }
                                ]
                            },
                            timetable_period_id: {
                                bsonType: ["int", "long", "null"],
                                minimum: 1
                            },
                            teacher_id: { bsonType: ["int", "long"], minimum: 1 },
                            period_number: {
                                bsonType: ["int", "long", "null"],
                                minimum: 1,
                                maximum: 10
                            },
                            period_date: {
                                bsonType: ["date", "null"]
                            }
                        }
                    },

                    // ============================================================
                    // ACADEMIC SCOPE: Curriculum Hierarchy
                    // PURPOSE: Contextual classification within class, section, subject,
                    //          chapter, and syllabus topic.
                    // RULES:
                    //   - class_id is mandatory.
                    //   - section_id is nullable for class-wide lesson plans.
                    //   - subject_id is nullable for cross-subject resources.
                    //   - chapter_id is nullable for class-wide/subject-wide guides.
                    //   - topic_id is nullable for chapter-level resources.
                    // ============================================================
                    academic_scope: {
                        bsonType: "object",
                        required: ["class_id"],
                        additionalProperties: false,
                        properties: {
                            class_id: { bsonType: ["int", "long"], minimum: 1 },
                            section_id: { bsonType: ["int", "long", "null"], minimum: 1 },
                            subject_id: { bsonType: ["int", "long", "null"], minimum: 1 },
                            chapter_id: {
                                bsonType: ["string", "int", "long", "null"],
                                maxLength: 128
                            },
                            chapter_name: {
                                bsonType: ["string", "null"],
                                maxLength: 200
                            },
                            topic_id: {
                                bsonType: ["string", "int", "long", "null"],
                                maxLength: 128
                            },
                            topic_name: {
                                bsonType: ["string", "null"],
                                maxLength: 200
                            }
                        }
                    },

                    // ============================================================
                    // OWNER
                    // PURPOSE: Enforces explicit entity ownership.
                    // RESTRICTION: entity_type must be "LESSON_PLAN", and entity_id
                    //              must match lesson_plan.lesson_plan_id.
                    // ============================================================
                    owner: {
                        bsonType: "object",
                        required: ["entity_type", "entity_id"],
                        additionalProperties: false,
                        properties: {
                            entity_type: {
                                bsonType: "string",
                                enum: ["LESSON_PLAN"]
                            },
                            entity_id: {
                                oneOf: [
                                    { bsonType: ["int", "long"], minimum: 1 },
                                    {
                                        bsonType: "string",
                                        minLength: 1,
                                        maxLength: 128,
                                        pattern: "^[A-Za-z0-9_-]+$"
                                    }
                                ]
                            }
                        }
                    },

                    // ============================================================
                    // CLASSIFICATION
                    // PURPOSE: Describes educational role and attachment category.
                    // ALLOWED ATTACHMENT TYPES: RESOURCE, ATTACHMENT, REFERENCE, MEDIA
                    // ============================================================
                    classification: {
                        bsonType: "object",
                        required: ["category", "attachment_type"],
                        additionalProperties: false,
                        properties: {
                            category: {
                                bsonType: "string",
                                enum: ["LESSON_PLAN"]
                            },
                            sub_category: {
                                bsonType: ["string", "null"],
                                maxLength: 100
                            },
                            attachment_type: {
                                bsonType: "string",
                                enum: ["RESOURCE", "ATTACHMENT", "REFERENCE", "MEDIA"]
                            }
                        }
                    },

                    // ============================================================
                    // FILE METADATA
                    // PURPOSE: Describes the binary payload stored in S3.
                    //          MongoDB never stores actual file binaries.
                    // ============================================================
                    file: {
                        bsonType: "object",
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

                    // ============================================================
                    // STORAGE REFERENCE (AWS S3)
                    // PURPOSE: Direct pointer to private S3 object.
                    // KEY CONVENTION:
                    // lessons/{school_id}/{branch_id}/{academic_year_id}/{lesson_plan_id}/{document_id}/v{version}/{filename}
                    // ============================================================
                    storage: {
                        bsonType: "object",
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
                            },
                            version_id: {
                                bsonType: ["string", "null"],
                                maxLength: 512
                            }
                        }
                    },

                    // ============================================================
                    // SECURITY
                    // PURPOSE: Visibility flag for metadata exposure.
                    // ============================================================
                    security: {
                        bsonType: "object",
                        required: ["visibility"],
                        additionalProperties: false,
                        properties: {
                            visibility: {
                                bsonType: "string",
                                enum: ["PRIVATE", "RESTRICTED", "PUBLIC"]
                            }
                        }
                    },

                    // ============================================================
                    // LIFECYCLE & DELETION AUDIT
                    // ALLOWED STATUSES: UPLOADING, ACTIVE, FAILED, DELETED, QUARANTINED
                    // INVARIANT: Non-DELETED must have deleted_at=null & deleted_by=null.
                    //            DELETED must have valid date and user ID.
                    // ============================================================
                    lifecycle: {
                        bsonType: "object",
                        required: ["status"],
                        additionalProperties: false,
                        properties: {
                            status: {
                                bsonType: "string",
                                enum: ["UPLOADING", "ACTIVE", "FAILED", "DELETED", "QUARANTINED"]
                            },
                            deleted_at: { bsonType: ["date", "null"] },
                            deleted_by: { bsonType: ["int", "long", "null"], minimum: 1 }
                        }
                    },

                    // SQL user ID who initiated upload
                    uploaded_by: { bsonType: ["int", "long"], minimum: 1 },

                    // SQL user ID who last updated metadata
                    updated_by: { bsonType: ["int", "long", "null"], minimum: 1 },

                    // ============================================================
                    // PREVIEW (OPTIONAL)
                    // Populated after preview thumbnail is generated and saved in S3
                    // ============================================================
                    preview: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["available", "object_key", "mime_type"],
                                additionalProperties: false,
                                properties: {
                                    available: { bsonType: "bool" },
                                    object_key: { bsonType: "string", minLength: 1, maxLength: 1024 },
                                    mime_type: {
                                        bsonType: "string",
                                        pattern: "^[a-z0-9!#$&^_.+-]+/[a-z0-9!#$&^_.+-]+$",
                                        minLength: 3,
                                        maxLength: 200
                                    }
                                }
                            }
                        ]
                    },

                    // ============================================================
                    // PROCESSING (OPTIONAL)
                    // Background antivirus scan, OCR, or preview generation status
                    // ============================================================
                    processing: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["status"],
                                additionalProperties: false,
                                properties: {
                                    status: {
                                        bsonType: "string",
                                        enum: ["NOT_REQUIRED", "PENDING", "PROCESSING", "COMPLETED", "FAILED"]
                                    },
                                    processed_at: { bsonType: ["date", "null"] },
                                    processor_version: { bsonType: ["string", "null"], maxLength: 100 },
                                    error_code: { bsonType: ["string", "null"], maxLength: 100 }
                                }
                            }
                        ]
                    },

                    // ============================================================
                    // STORAGE CLEANUP (OPTIONAL)
                    // Asynchronous S3 object purge tracking upon deletion or failed upload
                    // ============================================================
                    storage_cleanup: {
                        oneOf: [
                            { bsonType: "null" },
                            {
                                bsonType: "object",
                                required: ["status", "attempts"],
                                additionalProperties: false,
                                properties: {
                                    status: {
                                        bsonType: "string",
                                        enum: ["PENDING", "COMPLETED", "FAILED"]
                                    },
                                    attempts: { bsonType: ["int", "long"], minimum: 0 },
                                    last_attempt_at: { bsonType: ["date", "null"] },
                                    last_error: { bsonType: ["string", "null"], maxLength: 2000 }
                                }
                            }
                        ]
                    },

                    // Server-generated UTC timestamps
                    created_at: { bsonType: "date" },
                    updated_at: { bsonType: "date" }
                }
            }
        },

        // Cross-Field Rule 1: Owner entity_id must strictly match lesson_plan.lesson_plan_id
        {
            $expr: {
                $eq: ["$owner.entity_id", "$lesson_plan.lesson_plan_id"]
            }
        },

        // Cross-Field Rule 2: Storage provider must strictly be AWS_S3
        {
            "storage.provider": "AWS_S3"
        },

        // Cross-Field Rule 3: Owner entity type and classification category must both be LESSON_PLAN
        {
            "owner.entity_type": "LESSON_PLAN",
            "classification.category": "LESSON_PLAN"
        },

        // Cross-Field Rule 4: Syllabus Hierarchy Invariant
        // A topic cannot exist without an associated chapter.
        {
            $or: [
                { "academic_scope.topic_id": null },
                { "academic_scope.chapter_id": { $ne: null } }
            ]
        },

        // Cross-Field Rule 5: Deletion Audit Invariant
        {
            $or: [
                {
                    "lifecycle.status": { $ne: "DELETED" },
                    "lifecycle.deleted_at": null,
                    "lifecycle.deleted_by": null
                },
                {
                    "lifecycle.status": "DELETED",
                    "lifecycle.deleted_at": { $type: "date" },
                    "lifecycle.deleted_by": { $type: ["int", "long"] }
                }
            ]
        }
    ]
};
```

### `student_last_learning_resource`

- **Source:** `database/mongo/collections/022_student_last_learning_resource.js`
- **Purpose:** Remember ONLY the single most recently accessed/watched VIDEO by each student.

**Validation script**

```javascript
var validator = {
    $jsonSchema: {
        bsonType: "object",
        required: [
            "student_id",
            "school_id",
            "branch_id",
            "academic_year_id",
            "class_id",
            "section_id",
            "last_video",
            "updated_at"
        ],
        additionalProperties: false,
        properties: {
            _id: { bsonType: ["objectId", "string"] },
            student_id: { bsonType: "string", minLength: 1, maxLength: 128 },
            school_id: { bsonType: ["int", "long"], minimum: 1 },
            branch_id: { bsonType: ["int", "long"], minimum: 1 },
            academic_year_id: { bsonType: ["int", "long"], minimum: 1 },
            class_id: { bsonType: ["int", "long"], minimum: 1 },
            section_id: { bsonType: ["int", "long"], minimum: 1 },
            last_video: {
                bsonType: ["object", "null"],
                required: [
                    "resource_id",
                    "resource_type",
                    "source_type",
                    "subject_id",
                    "chapter_id",
                    "topic_id",
                    "last_accessed_at"
                ],
                additionalProperties: false,
                properties: {
                    resource_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    resource_type: {
                        bsonType: "string",
                        enum: ["VIDEO"]
                    },
                    source_type: {
                        bsonType: "string",
                        enum: ["TEACHER", "COMPASS"]
                    },
                    subject_id: { bsonType: ["int", "long"], minimum: 1 },
                    chapter_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    topic_id: { bsonType: "string", minLength: 1, maxLength: 128 },
                    last_accessed_at: { bsonType: "date" }
                }
            },
            updated_at: { bsonType: "date" }
        }
    }
};
```

### `student_subject_attentions`

- **Source:** `database/mongo/collections/027_student_subject_attentions.js`
- **Purpose:** Maintains subject-level student attention alerts automatically generated from: 1. Assessment Score is below passing marks (LOW_ASSESSMENT_SCORE: obtained_marks < pass_marks) 2. Homework / Assignment is pending or unsubmitted past due date (PENDING_HOMEWORK) 3. Attendance is absent in a specific subject period (ABSENT_ATTENDANCE)

**Validation script**

```javascript
var validator = {
    $jsonSchema: {
        bsonType: "object",
        required: [
            "student_id",
            "student_name",
            "school_id",
            "branch_id",
            "academic_year_id",
            "class_id",
            "class_name",
            "section_id",
            "section_name",
            "total_attentions_raised",
            "total_active_attentions",
            "subjects",
            "last_evaluated_at",
            "is_active",
            "created_at",
            "updated_at"
        ],
        additionalProperties: false,
        properties: {
            _id: { bsonType: ["objectId", "string"] },
            student_id: { bsonType: "int", minimum: 1 },
            student_name: { bsonType: "string", minLength: 1, maxLength: 150 },
            admission_number: { bsonType: ["string", "null"], maxLength: 50 },
            roll_number: { bsonType: ["string", "null"], maxLength: 50 },
            school_id: { bsonType: "int", minimum: 1 },
            branch_id: { bsonType: "int", minimum: 1 },
            academic_year_id: { bsonType: "int", minimum: 1 },
            class_id: { bsonType: "int", minimum: 1 },
            class_name: { bsonType: "string", minLength: 1, maxLength: 50 },
            section_id: { bsonType: "int", minimum: 1 },
            section_name: { bsonType: "string", minLength: 1, maxLength: 20 },
            total_attentions_raised: { bsonType: "int", minimum: 0 },
            total_active_attentions: { bsonType: "int", minimum: 0 },

            // Subjects array containing subject-specific attentions
            subjects: {
                bsonType: "array",
                items: {
                    bsonType: "object",
                    required: [
                        "subject_id",
                        "subject_name",
                        "subject_code",
                        "total_attentions_raised",
                        "active_attentions_count",
                        "attentions"
                    ],
                    additionalProperties: false,
                    properties: {
                        subject_id: { bsonType: "int", minimum: 1 },
                        subject_name: { bsonType: "string", minLength: 1, maxLength: 100 },
                        subject_code: { bsonType: "string", minLength: 1, maxLength: 30 },
                        assigned_teacher_id: { bsonType: ["int", "null"] },
                        assigned_teacher_name: { bsonType: ["string", "null"], maxLength: 150 },
                        total_attentions_raised: { bsonType: "int", minimum: 0 },
                        active_attentions_count: { bsonType: "int", minimum: 0 },

                        // List of attention items for this subject
                        attentions: {
                            bsonType: "array",
                            items: {
                                bsonType: "object",
                                required: [
                                    "attention_id",
                                    "attention_type",
                                    "title",
                                    "description",
                                    "trigger_source",
                                    "source_id",
                                    "triggered_at",
                                    "status"
                                ],
                                additionalProperties: false,
                                properties: {
                                    attention_id: { bsonType: "string", minLength: 1, maxLength: 64 },
                                    attention_type: {
                                        bsonType: "string",
                                        enum: [
                                            "LOW_ASSESSMENT_SCORE",
                                            "PENDING_HOMEWORK",
                                            "ABSENT_ATTENDANCE"
                                        ]
                                    },
                                    title: { bsonType: "string", minLength: 1, maxLength: 200 },
                                    description: { bsonType: "string", minLength: 1, maxLength: 500 },
                                    trigger_source: {
                                        bsonType: "string",
                                        enum: ["ASSESSMENT", "ASSIGNMENT_HOMEWORK", "ATTENDANCE"]
                                    },
                                    source_id: { bsonType: "int", minimum: 1 },
                                    triggered_at: { bsonType: "date" },
                                    status: {
                                        bsonType: "string",
                                        enum: ["ACTIVE", "ACKNOWLEDGED", "RESOLVED", "EXCUSED"]
                                    },
                                    acknowledged_at: { bsonType: ["date", "null"] },
                                    acknowledged_by_teacher_id: { bsonType: ["int", "null"] },
                                    resolved_at: { bsonType: ["date", "null"] },
                                    resolved_by_teacher_id: { bsonType: ["int", "null"] },
                                    resolution_remarks: { bsonType: ["string", "null"], maxLength: 500 },
                                    excused_reason: { bsonType: ["string", "null"], maxLength: 500 },

                                    // Contextual details for Assessment trigger (marks < pass_marks)
                                    assessment_details: {
                                        bsonType: ["object", "null"],
                                        required: [
                                            "assessment_id",
                                            "assessment_name",
                                            "max_marks",
                                            "pass_marks",
                                            "obtained_marks",
                                            "percentage"
                                        ],
                                        additionalProperties: false,
                                        properties: {
                                            assessment_id: { bsonType: "int", minimum: 1 },
                                            assessment_name: { bsonType: "string", minLength: 1, maxLength: 150 },
                                            exam_type: { bsonType: ["string", "null"], maxLength: 50 },
                                            max_marks: { bsonType: ["int", "double", "decimal"], minimum: 0 },
                                            pass_marks: { bsonType: ["int", "double", "decimal"], minimum: 0 },
                                            obtained_marks: { bsonType: ["int", "double", "decimal"], minimum: 0 },
                                            percentage: { bsonType: ["int", "double", "decimal"], minimum: 0, maximum: 100 }
                                        }
                                    },

                                    // Contextual details for Pending Homework trigger
                                    homework_details: {
                                        bsonType: ["object", "null"],
                                        required: [
                                            "homework_id",
                                            "homework_title",
                                            "assigned_date",
                                            "due_date",
                                            "submission_status"
                                        ],
                                        additionalProperties: false,
                                        properties: {
                                            homework_id: { bsonType: "int", minimum: 1 },
                                            homework_title: { bsonType: "string", minLength: 1, maxLength: 200 },
                                            assigned_date: { bsonType: "date" },
                                            due_date: { bsonType: "date" },
                                            days_overdue: { bsonType: ["int", "null"], minimum: 0 },
                                            submission_status: {
                                                bsonType: "string",
                                                enum: ["PENDING", "NOT_SUBMITTED", "LATE"]
                                            }
                                        }
                                    },

                                    // Contextual details for Absent Attendance trigger (subject period)
                                    attendance_details: {
                                        bsonType: ["object", "null"],
                                        required: [
                                            "attendance_date",
                                            "period_number",
                                            "attendance_status"
                                        ],
                                        additionalProperties: false,
                                        properties: {
                                            attendance_id: { bsonType: ["int", "null"], minimum: 1 },
                                            attendance_date: { bsonType: "date" },
                                            period_number: { bsonType: "int", minimum: 1 },
                                            period_time: { bsonType: ["string", "null"], maxLength: 30 },
                                            attendance_status: {
                                                bsonType: "string",
                                                enum: ["ABSENT", "UNEXCUSED_ABSENCE", "LATE"]
                                            }
                                        }
                                    }
                                }
                            }
                        },

                        // Optional subject-level performance health summary
                        subject_summary: {
                            bsonType: ["object", "null"],
                            additionalProperties: false,
                            properties: {
                                assessments_passed: { bsonType: "int", minimum: 0 },
                                assessments_failed: { bsonType: "int", minimum: 0 },
                                homework_submitted: { bsonType: "int", minimum: 0 },
                                homework_pending: { bsonType: "int", minimum: 0 },
                                subject_attendance_percent: {
                                    bsonType: ["int", "double", "decimal"],
                                    minimum: 0,
                                    maximum: 100
                                }
                            }
                        }
                    }
                }
            },

            last_evaluated_at: { bsonType: "date" },
            is_active: { bsonType: "int", enum: [1] },
            created_at: { bsonType: "date" },
            updated_at: { bsonType: "date" }
        }
    }
};
```

### `teacher_daily_progress_checklist`

- **Source:** `database/mongo/collections/026_teacher_daily_progress_checklist.js`
- **Purpose:** Maintains teacher daily productivity snapshot including: 1. Previous day's progress (date, completed task count, completion percentage, and status) 2. Today's dynamic checklist of scheduled tasks by class, section, subject, room number, timing (from-to), and task type: - ATTENDANCE (period attendance marking) - HOMEWORK_REVIEW (checking student submissions) - MEETING (parent/student/department meetings - class/section optional) - RESOURCE_UPLOAD (study material / video / notes publishing) - ASSESSMENT_EVALUATION (grading test papers) - CLASSWORK / OTHER

**Validation script**

```javascript
var validator = {
    $jsonSchema: {
        bsonType: "object",
        required: [
            "teacher_id",
            "school_id",
            "branch_id",
            "academic_year_id",
            "as_of_date",
            "previous_day_progress",
            "checklist_items",
            "summary",
            "is_active",
            "created_at",
            "updated_at"
        ],
        additionalProperties: false,
        properties: {
            _id: { bsonType: ["objectId", "string"] },
            teacher_id: { bsonType: "int", minimum: 1 },
            school_id: { bsonType: "int", minimum: 1 },
            branch_id: { bsonType: "int", minimum: 1 },
            academic_year_id: { bsonType: "int", minimum: 1 },
            as_of_date: { bsonType: "date" },
            
            // Previous Day's Progress Tracking
            previous_day_progress: {
                bsonType: "object",
                required: [
                    "date",
                    "total_tasks",
                    "completed_tasks",
                    "completion_percent",
                    "status"
                ],
                additionalProperties: false,
                properties: {
                    date: { bsonType: "date" },
                    total_tasks: { bsonType: "int", minimum: 0 },
                    completed_tasks: { bsonType: "int", minimum: 0 },
                    completion_percent: {
                        bsonType: ["int", "double", "decimal"],
                        minimum: 0,
                        maximum: 100
                    },
                    status: {
                        bsonType: "string",
                        enum: ["all_completed", "partially_completed", "pending", "no_tasks"]
                    },
                    summary_notes: { bsonType: ["string", "null"], maxLength: 500 }
                }
            },

            // Today's Dynamic Checklist
            checklist_items: {
                bsonType: "array",
                items: {
                    bsonType: "object",
                    required: [
                        "item_id",
                        "task_title",
                        "task_type",
                        "timing",
                        "priority",
                        "is_completed"
                    ],
                    additionalProperties: false,
                    properties: {
                        item_id: { bsonType: "string", minLength: 1, maxLength: 64 },
                        task_title: { bsonType: "string", minLength: 1, maxLength: 250 },
                        task_type: {
                            bsonType: "string",
                            enum: [
                                "ATTENDANCE",
                                "HOMEWORK_REVIEW",
                                "MEETING",
                                "RESOURCE_UPLOAD",
                                "ASSESSMENT_EVALUATION",
                                "CLASSWORK",
                                "OTHER"
                            ]
                        },
                        // Class and Section are nullable/optional to support MEETINGS, RESOURCE_UPLOADS, and OTHER tasks
                        class_id: { bsonType: ["int", "null"], minimum: 1 },
                        class_name: { bsonType: ["string", "null"], maxLength: 50 },
                        section_id: { bsonType: ["int", "null"], minimum: 1 },
                        section_name: { bsonType: ["string", "null"], maxLength: 20 },
                        subject_id: { bsonType: ["int", "null"] },
                        subject_name: { bsonType: ["string", "null"], maxLength: 100 },
                        room_no: { bsonType: ["string", "null"], maxLength: 50 },
                        timing: {
                            bsonType: "object",
                            required: ["from_time", "to_time"],
                            additionalProperties: false,
                            properties: {
                                from_time: { bsonType: "string", minLength: 4, maxLength: 15 },
                                to_time: { bsonType: "string", minLength: 4, maxLength: 15 }
                            }
                        },
                        // Student scope supports ENTIRE_SECTION, INDIVIDUAL_STUDENT, and GROUP (with group details)
                        student_scope: {
                            bsonType: ["object", "null"],
                            required: ["scope_type"],
                            additionalProperties: false,
                            properties: {
                                scope_type: {
                                    bsonType: "string",
                                    enum: ["ENTIRE_SECTION", "INDIVIDUAL_STUDENT", "GROUP"]
                                },
                                student_id: { bsonType: ["int", "null"] },
                                student_name: { bsonType: ["string", "null"], maxLength: 150 },
                                group_id: { bsonType: ["int", "string", "null"] },
                                group_name: { bsonType: ["string", "null"], maxLength: 100 },
                                student_ids: {
                                    bsonType: ["array", "null"],
                                    items: { bsonType: "int" }
                                }
                            }
                        },
                        priority: {
                            bsonType: "string",
                            enum: ["HIGH", "MEDIUM", "LOW"]
                        },
                        is_completed: { bsonType: "bool" },
                        completed_at: { bsonType: ["date", "null"] },
                        completed_by_user_id: { bsonType: ["int", "null"] },
                        reference_id: { bsonType: ["string", "int", "null"] },
                        remarks: { bsonType: ["string", "null"], maxLength: 500 }
                    }
                }
            },

            // Pre-aggregated metrics for instant UI consumption
            summary: {
                bsonType: "object",
                required: ["total_items", "completed_items", "pending_items"],
                additionalProperties: false,
                properties: {
                    total_items: { bsonType: "int", minimum: 0 },
                    completed_items: { bsonType: "int", minimum: 0 },
                    pending_items: { bsonType: "int", minimum: 0 }
                }
            },

            is_active: { bsonType: "int", enum: [1] },
            created_at: { bsonType: "date" },
            updated_at: { bsonType: "date" }
        }
    }
};
```

---

## Not stored in Mongo

### Connect

- Chat / group message history → Parquet `chat_events`
- Unread / presence / recent message cache → Redis
- Removed: meeting “I'm Interested”

### Overview (SQL / API)

- Classes KPI (timetable + attendance)
- Assignments KPI
- Next assessment card (`exam_schedule`)
- Teacher homework / assignment checklist rows

---

## Apply (local)

```javascript
load("database/mongo/collections/001_student_mission_control_daily.js");
load("database/mongo/collections/002_student_compass_intelligence_daily.js");
load("database/mongo/collections/003_student_learning_health_daily.js");
load("database/mongo/collections/004_class_subject_syllabus.js");
load("database/mongo/collections/005_learning_resource(documets).js");
load("database/mongo/collections/008_connect_conversation.js");
load("database/mongo/collections/009_connect_meeting.js");
load("database/mongo/collections/010_connect_community.js");
load("database/mongo/collections/011_connect_community_member.js");
load("database/mongo/collections/012_connect_community_join_request.js");
load("database/mongo/collections/013_connect_community_post.js");
load("database/mongo/collections/015_connect_community_post_like.js");
load("database/mongo/collections/016_connect_community_discussion.js");
load("database/mongo/collections/018_connect_community_poll.js");
load("database/mongo/collections/019_connect_community_poll_vote.js");
load("database/mongo/collections/020_connect_conversation_user_state.js");
load("database/mongo/collections/020_user_jwt_token.js");
load("database/mongo/collections/021_course_progress.js");
load("database/mongo/collections/022_student_last_learning_resource.js");
load("database/mongo/collections/023_thinkigen_documents.js");
load("database/mongo/collections/024_connect_community_production_hardening.js");
load("database/mongo/collections/025_career_explorer.js");
load("database/mongo/collections/026_teacher_daily_progress_checklist.js");
load("database/mongo/collections/027_student_subject_attentions.js");
load("database/mongo/collections/028_lesson_plan_documents.js");
load("database/mongo/collections/05_exam_paper.js");
```

Or run each file in `mongosh` against the Organization database.

---

## Regenerate this document

```bash
python database/scripts/generate_mongodb_collections_reference.py
```

## Related docs

| Doc | Path |
|-----|------|
| SQL full table reference | [full-table-reference.md](./full-table-reference.md) |
| Mongo apply notes | `database/mongo/README.md` |
| Chat Parquet | `database/parquet/connect_chat_events.md` |
| Community Parquet | `database/parquet/connect_community_events.md` |
| Redis keys | `database/redis/connect_keys.md` |

component output="false" {
    variables.datasource = "CareBridgeDSN";
    public any function init(string datasource="CareBridgeDSN") output="false" { variables.datasource=arguments.datasource; return this; }

    private void function requirePermission(required array permissions, required string code) output="false" {
        if (arrayFindNoCase(arguments.permissions,arguments.code) EQ 0)
            throw(type="CareBridge.Security.Forbidden",message="You are not authorised to perform this clinical action.");
    }
    private void function requireFacility(required numeric orgId, required numeric facilityId, required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        var allowed=arguments.isNetworkAdmin; var f={};
        for (f in arguments.assignedFacilities) if (val(f.id) EQ arguments.facilityId) allowed=true;
        if (!allowed OR arguments.facilityId LTE 0) throw(type="CareBridge.Security.Forbidden",message="Select an authorised facility workspace.");
        var q=queryExecute("SELECT id FROM facilities WHERE id=:facility AND organisation_id=:org AND status='ACTIVE'",
            {facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!q.recordCount) throw(type="CareBridge.Security.Forbidden",message="The active facility is unavailable.");
    }
    private query function getEncounterRow(required numeric orgId, required numeric facilityId, required numeric encounterId) output="false" {
        var q=queryExecute("SELECT e.*,p.patient_number,COALESCE(n.first_name,'') AS first_name,COALESCE(n.last_name,'') AS last_name,d.name AS department_name FROM encounters e INNER JOIN patients p ON p.id=e.patient_id AND p.organisation_id=e.organisation_id LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 LEFT JOIN departments d ON d.id=e.department_id AND d.facility_id=e.facility_id WHERE e.id=:id AND e.organisation_id=:org AND e.facility_id=:facility",
            {id={value=arguments.encounterId,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!q.recordCount) throw(type="CareBridge.Clinical.NotFound",message="The encounter was not found in the active facility.");
        return q;
    }
    private void function audit(required numeric orgId, required numeric facilityId, required numeric userId, required string action, required numeric entityId, required string description) output="false" {
        queryExecute("INSERT INTO audit_logs (organisation_id,facility_id,user_id,action,entity_type,entity_id,description) VALUES (:org,:facility,:user,:action,'ENCOUNTER',:entity,:description)",
            {org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"},action={value=arguments.action,cfsqltype="cf_sql_varchar"},entity={value=arguments.entityId,cfsqltype="cf_sql_bigint"},description={value=left(arguments.description,500),cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource});
    }

    public query function listWorklist(required numeric orgId, required numeric facilityId, required boolean isNetworkAdmin, required array assignedFacilities, required array permissions) output="false" {
        requirePermission(arguments.permissions,"CLINICAL.ENCOUNTERS.VIEW");
        requireFacility(arguments.orgId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        return queryExecute("SELECT qe.id AS queue_entry_id,qe.queue_number,qe.status AS queue_status,qe.priority,qe.checked_in_at,qe.encounter_id,p.patient_number,COALESCE(n.first_name,'') AS first_name,COALESCE(n.last_name,'') AS last_name,a.appointment_type,q.queue_name,d.name AS department_name FROM queue_entries qe INNER JOIN patients p ON p.id=qe.patient_id AND p.organisation_id=qe.organisation_id LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 LEFT JOIN appointments a ON a.id=qe.appointment_id LEFT JOIN queues q ON q.id=qe.queue_id LEFT JOIN departments d ON d.id=q.department_id AND d.facility_id=qe.facility_id WHERE qe.organisation_id=:org AND qe.facility_id=:facility AND qe.checked_in_at>=CURDATE() AND qe.checked_in_at<DATE_ADD(CURDATE(),INTERVAL 1 DAY) AND qe.status IN ('IN_SERVICE','CALLED','WAITING') ORDER BY CASE qe.status WHEN 'IN_SERVICE' THEN 0 WHEN 'CALLED' THEN 1 ELSE 2 END,qe.checked_in_at",
            {org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
    }
    public numeric function startEncounter(required numeric orgId, required numeric facilityId, required numeric userId, required numeric queueEntryId, required boolean isNetworkAdmin, required array assignedFacilities, required array permissions) output="false" {
        requirePermission(arguments.permissions,"CLINICAL.ENCOUNTERS.CREATE");
        requireFacility(arguments.orgId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        var entry=queryNew("id");
        var encounterId=0;
        var encounterNo="";
        var apptType="WALK_IN";
        var departmentId=0;
        var appointmentId=0;

        transaction {
            entry=queryExecute(
                "SELECT qe.id,qe.patient_id,qe.appointment_id,qe.encounter_id,qe.status,qe.queue_id,q.department_id
                 FROM queue_entries qe
                 INNER JOIN queues q ON q.id=qe.queue_id AND q.facility_id=qe.facility_id
                 WHERE qe.id=:entry AND qe.organisation_id=:org AND qe.facility_id=:facility
                 FOR UPDATE",
                {
                    entry={value=arguments.queueEntryId,cfsqltype="cf_sql_bigint"},
                    org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},
                    facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}
                },
                {datasource=variables.datasource}
            );

            if (!entry.recordCount)
                throw(type="CareBridge.Clinical.QueueEntryNotFound",message="Queue entry not found in this facility.");

            if (entry.status[1] NEQ "IN_SERVICE")
                throw(type="CareBridge.Clinical.QueueNotInService",message="The patient must be marked In Service before starting a clinical encounter.");

            /*
             * ColdFusion may expose nullable BIGINT query columns as an
             * empty string. Never bind that empty string as CF_SQL_BIGINT.
             * Use a numeric placeholder with null=true for optional IDs.
             */
            if (len(trim(toString(entry.department_id[1]))))
                departmentId=val(entry.department_id[1]);

            if (len(trim(toString(entry.appointment_id[1]))))
                appointmentId=val(entry.appointment_id[1]);

            if (len(trim(toString(entry.encounter_id[1]))) AND val(entry.encounter_id[1]) GT 0) {
                encounterId=val(entry.encounter_id[1]);
            } else {
                if (appointmentId GT 0) {
                    var aq=queryExecute(
                        "SELECT appointment_type FROM appointments
                         WHERE id=:id AND organisation_id=:org AND facility_id=:facility",
                        {
                            id={value=appointmentId,cfsqltype="cf_sql_bigint"},
                            org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},
                            facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}
                        },
                        {datasource=variables.datasource}
                    );
                    if (aq.recordCount) apptType=aq.appointment_type[1];
                }

                encounterNo="ENC-"&dateFormat(now(),"yyyymmdd")&"-"&uCase(left(replace(createUUID(),"-","","all"),8));

                queryExecute(
                    "INSERT INTO encounters
                     (organisation_id,facility_id,department_id,patient_id,appointment_id,encounter_number,encounter_type,status,started_at,attending_clinician_id,created_by)
                     VALUES (:org,:facility,:department,:patient,:appointment,:number,:type,'OPEN',CURRENT_TIMESTAMP(3),:clinician,:creator)",
                    {
                        org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},
                        facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                        department={value=departmentId,null=(departmentId LTE 0),cfsqltype="cf_sql_bigint"},
                        patient={value=val(entry.patient_id[1]),cfsqltype="cf_sql_bigint"},
                        appointment={value=appointmentId,null=(appointmentId LTE 0),cfsqltype="cf_sql_bigint"},
                        number={value=encounterNo,cfsqltype="cf_sql_varchar"},
                        type={value=apptType,cfsqltype="cf_sql_varchar"},
                        clinician={value=arguments.userId,cfsqltype="cf_sql_bigint"},
                        creator={value=arguments.userId,cfsqltype="cf_sql_bigint"}
                    },
                    {datasource=variables.datasource}
                );

                var idq=queryExecute("SELECT LAST_INSERT_ID() AS new_id",{}, {datasource=variables.datasource});
                encounterId=val(idq.new_id[1]);

                queryExecute(
                    "UPDATE queue_entries
                     SET encounter_id=:encounter
                     WHERE id=:entry AND organisation_id=:org AND facility_id=:facility AND encounter_id IS NULL",
                    {
                        encounter={value=encounterId,cfsqltype="cf_sql_bigint"},
                        entry={value=arguments.queueEntryId,cfsqltype="cf_sql_bigint"},
                        org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},
                        facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}
                    },
                    {datasource=variables.datasource}
                );
            }
        }
        audit(arguments.orgId,arguments.facilityId,arguments.userId,"ENCOUNTER_STARTED",encounterId,"Clinical encounter started from reception queue entry #arguments.queueEntryId#.");
        return encounterId;
    }
    public struct function getEncounter(required numeric orgId, required numeric facilityId, required numeric userId, required numeric encounterId, required array permissions) output="false" {
        requirePermission(arguments.permissions,"CLINICAL.ENCOUNTERS.VIEW");
        var e=getEncounterRow(arguments.orgId,arguments.facilityId,arguments.encounterId);
        var notes=queryExecute("SELECT id,note_type,note_text,author_user_id,authored_at,status,signed_at,signed_by FROM clinical_notes WHERE encounter_id=:id ORDER BY authored_at DESC,id DESC",{id={value=arguments.encounterId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        var observations=queryExecute("SELECT id,observation_code,observation_name,numeric_value,text_value,unit,observed_at,recorded_by FROM patient_observations WHERE encounter_id=:id ORDER BY observed_at DESC,id DESC",{id={value=arguments.encounterId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        var diagnoses=queryExecute("SELECT id,diagnosis_code,diagnosis_description,diagnosis_type,status,recorded_by,recorded_at FROM encounter_diagnoses WHERE encounter_id=:id ORDER BY recorded_at DESC,id DESC",{id={value=arguments.encounterId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        return {encounter=e,notes=notes,observations=observations,diagnoses=diagnoses};
    }
    public void function addNote(required numeric orgId, required numeric facilityId, required numeric userId, required numeric encounterId, required string noteType, required string noteText, required array permissions) output="false" {
        requirePermission(arguments.permissions,"CLINICAL.NOTES.CREATE"); var e=getEncounterRow(arguments.orgId,arguments.facilityId,arguments.encounterId);
        if (e.status[1] NEQ "OPEN") throw(type="CareBridge.Clinical.EncounterClosed",message="Notes cannot be added to a closed encounter.");
        if (!len(trim(arguments.noteText))) throw(type="CareBridge.Validation.Note",message="Enter clinical note text.");
        queryExecute("INSERT INTO clinical_notes (encounter_id,note_type,note_text,author_user_id,authored_at,status) VALUES (:encounter,:type,:text,:user,CURRENT_TIMESTAMP(3),'DRAFT')",
            {encounter={value=arguments.encounterId,cfsqltype="cf_sql_bigint"},type={value=arguments.noteType,cfsqltype="cf_sql_varchar"},text={value=arguments.noteText,cfsqltype="cf_sql_longvarchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        audit(arguments.orgId,arguments.facilityId,arguments.userId,"CLINICAL_NOTE_CREATED",arguments.encounterId,"Draft clinical note added.");
    }
    public void function signNote(required numeric orgId, required numeric facilityId, required numeric userId, required numeric encounterId, required numeric noteId, required array permissions) output="false" {
        requirePermission(arguments.permissions,"CLINICAL.NOTES.CREATE"); getEncounterRow(arguments.orgId,arguments.facilityId,arguments.encounterId);
        var q=queryExecute("UPDATE clinical_notes SET status='SIGNED',signed_at=CURRENT_TIMESTAMP(3),signed_by=:user WHERE id=:note AND encounter_id=:encounter AND author_user_id=:user AND status='DRAFT'",
            {user={value=arguments.userId,cfsqltype="cf_sql_bigint"},note={value=arguments.noteId,cfsqltype="cf_sql_bigint"},encounter={value=arguments.encounterId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        var check=queryExecute("SELECT id,status,signed_by FROM clinical_notes WHERE id=:note AND encounter_id=:encounter",{note={value=arguments.noteId,cfsqltype="cf_sql_bigint"},encounter={value=arguments.encounterId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!check.recordCount OR check.status[1] NEQ "SIGNED" OR val(check.signed_by[1]) NEQ arguments.userId) throw(type="CareBridge.Clinical.NoteSignDenied",message="Only the note author can sign their own draft note.");
        audit(arguments.orgId,arguments.facilityId,arguments.userId,"CLINICAL_NOTE_SIGNED",arguments.encounterId,"Clinical note #arguments.noteId# signed; signed notes are immutable in this batch.");
    }
    public void function addObservation(required numeric orgId, required numeric facilityId, required numeric userId, required numeric encounterId, required string code, required string name, required string numericValue, required string textValue, required string unit, required array permissions) output="false" {
        requirePermission(arguments.permissions,"CLINICAL.OBSERVATIONS.MANAGE"); var e=getEncounterRow(arguments.orgId,arguments.facilityId,arguments.encounterId);
        if (e.status[1] NEQ "OPEN") throw(type="CareBridge.Clinical.EncounterClosed",message="Observations cannot be added to a closed encounter.");
        if (!len(trim(arguments.code)) OR !len(trim(arguments.name)) OR (!len(trim(arguments.numericValue)) AND !len(trim(arguments.textValue)))) throw(type="CareBridge.Validation.Observation",message="Provide an observation code, name and numeric or text value.");
        if (len(trim(arguments.numericValue)) AND !isNumeric(arguments.numericValue)) throw(type="CareBridge.Validation.ObservationValue",message="Numeric observation value must be numeric.");
        queryExecute("INSERT INTO patient_observations (encounter_id,observation_code,observation_name,numeric_value,text_value,unit,observed_at,recorded_by) VALUES (:encounter,:code,:name,:number,:text,:unit,CURRENT_TIMESTAMP(3),:user)",
            {encounter={value=arguments.encounterId,cfsqltype="cf_sql_bigint"},code={value=left(trim(arguments.code),50),cfsqltype="cf_sql_varchar"},name={value=left(trim(arguments.name),100),cfsqltype="cf_sql_varchar"},number={value=arguments.numericValue,null=!len(trim(arguments.numericValue)),cfsqltype="cf_sql_decimal"},text={value=arguments.textValue,null=!len(trim(arguments.textValue)),cfsqltype="cf_sql_varchar"},unit={value=arguments.unit,null=!len(trim(arguments.unit)),cfsqltype="cf_sql_varchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        audit(arguments.orgId,arguments.facilityId,arguments.userId,"CLINICAL_OBSERVATION_RECORDED",arguments.encounterId,"Observation #arguments.code# recorded.");
    }
    public void function addDiagnosis(required numeric orgId, required numeric facilityId, required numeric userId, required numeric encounterId, required string diagnosisCode, required string description, required string diagnosisType, required array permissions) output="false" {
        requirePermission(arguments.permissions,"CLINICAL.DIAGNOSES.MANAGE"); var e=getEncounterRow(arguments.orgId,arguments.facilityId,arguments.encounterId);
        if (e.status[1] NEQ "OPEN") throw(type="CareBridge.Clinical.EncounterClosed",message="Diagnoses cannot be added to a closed encounter.");
        if (!len(trim(arguments.description)) OR !listFindNoCase("PRIMARY,SECONDARY,DIFFERENTIAL",arguments.diagnosisType)) throw(type="CareBridge.Validation.Diagnosis",message="Provide a diagnosis description and valid diagnosis type.");
        queryExecute("INSERT INTO encounter_diagnoses (encounter_id,diagnosis_code,diagnosis_description,diagnosis_type,status,recorded_by) VALUES (:encounter,:code,:description,:type,'ACTIVE',:user)",
            {encounter={value=arguments.encounterId,cfsqltype="cf_sql_bigint"},code={value=arguments.diagnosisCode,null=!len(trim(arguments.diagnosisCode)),cfsqltype="cf_sql_varchar"},description={value=left(trim(arguments.description),255),cfsqltype="cf_sql_varchar"},type={value=arguments.diagnosisType,cfsqltype="cf_sql_varchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        audit(arguments.orgId,arguments.facilityId,arguments.userId,"CLINICAL_DIAGNOSIS_RECORDED",arguments.encounterId,"Diagnosis recorded: #arguments.description#.");
    }
    public void function closeEncounter(required numeric orgId, required numeric facilityId, required numeric userId, required numeric encounterId, required array permissions) output="false" {
        requirePermission(arguments.permissions,"CLINICAL.ENCOUNTERS.UPDATE"); var e=getEncounterRow(arguments.orgId,arguments.facilityId,arguments.encounterId);
        if (e.status[1] NEQ "OPEN") throw(type="CareBridge.Clinical.EncounterState",message="Only an open encounter can be closed.");
        queryExecute("UPDATE encounters SET status='COMPLETED',ended_at=CURRENT_TIMESTAMP(3) WHERE id=:id AND organisation_id=:org AND facility_id=:facility AND status='OPEN'",
            {id={value=arguments.encounterId,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        audit(arguments.orgId,arguments.facilityId,arguments.userId,"ENCOUNTER_COMPLETED",arguments.encounterId,"Clinical encounter completed.");
    }
}

component output="false" {
    variables.datasource = "CareBridgeDSN";

    public any function init(string datasource="CareBridgeDSN") output="false" {
        variables.datasource=arguments.datasource;
        return this;
    }

    private void function requirePermission(required array permissions, required string code) output="false" {
        if (arrayFindNoCase(arguments.permissions,arguments.code) EQ 0)
            throw(type="CareBridge.Security.Forbidden",message="You are not authorised to perform this appointment or queue action.");
    }

    private void function requireFacility(required numeric organisationId, required numeric facilityId,
        required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        var allowed=arguments.isNetworkAdmin;
        var f={};
        for (f in arguments.assignedFacilities) if (val(f.id) EQ arguments.facilityId) allowed=true;
        if (!allowed) throw(type="CareBridge.Security.Forbidden",message="You do not have access to the active facility.");
        var q=queryExecute("SELECT id FROM facilities WHERE id=:facility AND organisation_id=:org AND status='ACTIVE'",
            {facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource});
        if (!q.recordCount) throw(type="CareBridge.Security.Forbidden",message="The selected facility is unavailable.");
    }

    private void function audit(required numeric orgId, required numeric facilityId, required numeric userId,
        required string action, required string entityType, required numeric entityId, required string description) output="false" {
        queryExecute("INSERT INTO audit_logs (organisation_id,facility_id,user_id,action,entity_type,entity_id,description,ip_address) VALUES (:org,:facility,:user,:action,:type,:entity,:description,:ip)",
            {org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
             user={value=arguments.userId,cfsqltype="cf_sql_bigint"},action={value=arguments.action,cfsqltype="cf_sql_varchar"},
             type={value=arguments.entityType,cfsqltype="cf_sql_varchar"},entity={value=arguments.entityId,cfsqltype="cf_sql_bigint"},
             description={value=left(arguments.description,500),cfsqltype="cf_sql_varchar"},ip={value=left(cgi.remote_addr,45),cfsqltype="cf_sql_varchar"}},
            {datasource=variables.datasource});
    }

    public query function listAppointments(required numeric organisationId, required numeric facilityId,
        required boolean isNetworkAdmin, required array assignedFacilities, required array permissions,
        string searchTerm="", string dateFrom="", string dateTo="") output="false" {
        requirePermission(arguments.permissions,"APPOINTMENTS.APPOINTMENTS.VIEW");
        requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        var sql="SELECT a.id,a.appointment_number,a.scheduled_start,a.scheduled_end,a.appointment_type,a.status,a.reason,
            p.patient_number,COALESCE(n.first_name,'') AS first_name,COALESCE(n.last_name,'') AS last_name,
            d.name AS department_name
            FROM appointments a INNER JOIN patients p ON p.id=a.patient_id AND p.organisation_id=a.organisation_id
            LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1
            LEFT JOIN departments d ON d.id=a.department_id AND d.facility_id=a.facility_id
            WHERE a.organisation_id=:org AND a.facility_id=:facility";
        var params={org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}};
        if (len(trim(arguments.searchTerm))) { sql &= " AND (a.appointment_number LIKE :term OR p.patient_number LIKE :term OR n.first_name LIKE :term OR n.last_name LIKE :term)"; params.term={value="%"&trim(arguments.searchTerm)&"%",cfsqltype="cf_sql_varchar"}; }
        if (len(arguments.dateFrom)) { sql &= " AND a.scheduled_start >= :dateFrom"; params.dateFrom={value=arguments.dateFrom&" 00:00:00",cfsqltype="cf_sql_timestamp"}; }
        if (len(arguments.dateTo)) { sql &= " AND a.scheduled_start < DATE_ADD(:dateTo, INTERVAL 1 DAY)"; params.dateTo={value=arguments.dateTo&" 00:00:00",cfsqltype="cf_sql_timestamp"}; }
        sql &= " ORDER BY a.scheduled_start DESC LIMIT 250";
        return queryExecute(sql,params,{datasource=variables.datasource});
    }

    public query function listPatients(required numeric organisationId, required array permissions) output="false" {
        requirePermission(arguments.permissions,"APPOINTMENTS.APPOINTMENTS.CREATE");
        return queryExecute("SELECT p.id,p.patient_number,COALESCE(n.first_name,'') first_name,COALESCE(n.last_name,'') last_name FROM patients p LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 WHERE p.organisation_id=:org AND p.status='ACTIVE' ORDER BY n.last_name,n.first_name LIMIT 1000",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
    }

    public query function listDepartments(required numeric organisationId, required numeric facilityId,
        required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        return queryExecute("SELECT id,department_code,name FROM departments WHERE organisation_id=:org AND facility_id=:facility AND status='ACTIVE' ORDER BY name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
    }

    public query function listQueues(required numeric organisationId, required numeric facilityId,
        required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        return queryExecute("SELECT q.id,q.queue_code,q.queue_name,q.department_id,d.name department_name,q.status FROM queues q LEFT JOIN departments d ON d.id=q.department_id AND d.facility_id=q.facility_id WHERE q.organisation_id=:org AND q.facility_id=:facility ORDER BY q.queue_name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
    }

    public numeric function saveAppointment(required numeric organisationId, required numeric facilityId, required numeric userId,
        required numeric patientId, numeric departmentId=0, required string scheduledStart, string scheduledEnd="",
        string appointmentType="CONSULTATION", string reason="", required array permissions,
        required boolean isNetworkAdmin, required array assignedFacilities, numeric appointmentId=0) output="false" {
        requirePermission(arguments.permissions,arguments.appointmentId GT 0 ? "APPOINTMENTS.APPOINTMENTS.UPDATE" : "APPOINTMENTS.APPOINTMENTS.CREATE");
        requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        var patientQ=queryExecute("SELECT id FROM patients WHERE id=:patient AND organisation_id=:org AND status='ACTIVE'",
            {patient={value=arguments.patientId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!patientQ.recordCount) throw(type="CareBridge.Validation.Patient",message="Select an active patient in this organisation.");
        if (!isDate(arguments.scheduledStart)) throw(type="CareBridge.Validation.Schedule",message="Enter a valid appointment date and time.");
        if (len(arguments.scheduledEnd) AND !isDate(arguments.scheduledEnd)) throw(type="CareBridge.Validation.Schedule",message="Enter a valid appointment end time.");
        if (len(arguments.scheduledEnd) AND dateCompare(parseDateTime(arguments.scheduledEnd),parseDateTime(arguments.scheduledStart)) LTE 0)
            throw(type="CareBridge.Validation.Schedule",message="Appointment end must be after its start.");
        if (arguments.departmentId GT 0) {
            var dq=queryExecute("SELECT id FROM departments WHERE id=:id AND organisation_id=:org AND facility_id=:facility AND status='ACTIVE'",
                {id={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            if (!dq.recordCount) throw(type="CareBridge.Validation.Department",message="The selected department does not belong to this facility.");
        }
        var idQ=queryNew("new_id","bigint"); var newId=arguments.appointmentId;
        transaction {
            if (arguments.appointmentId GT 0) {
                queryExecute("UPDATE appointments SET patient_id=:patient,department_id=:department,scheduled_start=:startAt,scheduled_end=:endAt,appointment_type=:type,reason=:reason WHERE id=:id AND organisation_id=:org AND facility_id=:facility AND status NOT IN ('CANCELLED','COMPLETED')",
                    {patient={value=arguments.patientId,cfsqltype="cf_sql_bigint"},department={value=arguments.departmentId GT 0 ? arguments.departmentId : javacast("null", ""),cfsqltype="cf_sql_bigint",null=arguments.departmentId LTE 0},startAt={value=parseDateTime(arguments.scheduledStart),cfsqltype="cf_sql_timestamp"},endAt={value=len(arguments.scheduledEnd) ? parseDateTime(arguments.scheduledEnd) : javacast("null",""),cfsqltype="cf_sql_timestamp",null=!len(arguments.scheduledEnd)},type={value=ucase(arguments.appointmentType),cfsqltype="cf_sql_varchar"},reason={value=arguments.reason,cfsqltype="cf_sql_longvarchar"},id={value=arguments.appointmentId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
                audit(arguments.organisationId,arguments.facilityId,arguments.userId,"APPOINTMENT_UPDATED","APPOINTMENT",arguments.appointmentId,"Appointment details updated.");
            } else {
                queryExecute("INSERT INTO appointments (organisation_id,facility_id,department_id,patient_id,appointment_number,scheduled_start,scheduled_end,appointment_type,status,reason,booked_by) VALUES (:org,:facility,:department,:patient,:temporaryNumber,:startAt,:endAt,:type,'BOOKED',:reason,:user)",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},department={value=arguments.departmentId GT 0 ? arguments.departmentId : javacast("null", ""),cfsqltype="cf_sql_bigint",null=arguments.departmentId LTE 0},patient={value=arguments.patientId,cfsqltype="cf_sql_bigint"},temporaryNumber={value="TMP-"&replace(createUUID(),"-","","all"),cfsqltype="cf_sql_varchar"},startAt={value=parseDateTime(arguments.scheduledStart),cfsqltype="cf_sql_timestamp"},endAt={value=len(arguments.scheduledEnd) ? parseDateTime(arguments.scheduledEnd) : javacast("null",""),cfsqltype="cf_sql_timestamp",null=!len(arguments.scheduledEnd)},type={value=ucase(arguments.appointmentType),cfsqltype="cf_sql_varchar"},reason={value=arguments.reason,cfsqltype="cf_sql_longvarchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
                idQ=queryExecute("SELECT LAST_INSERT_ID() new_id",{},{datasource=variables.datasource}); newId=idQ.new_id[1];
                var apptNo="CB-"&dateFormat(now(),"yyyymmdd")&"-"&numberFormat(newId,"000000");
                queryExecute("UPDATE appointments SET appointment_number=:number WHERE id=:id",{number={value=apptNo,cfsqltype="cf_sql_varchar"},id={value=newId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
                audit(arguments.organisationId,arguments.facilityId,arguments.userId,"APPOINTMENT_BOOKED","APPOINTMENT",newId,"Appointment booked.");
            }
        }
        return newId;
    }

    public query function getAppointment(required numeric organisationId, required numeric facilityId, required numeric appointmentId,
        required boolean isNetworkAdmin, required array assignedFacilities, required array permissions) output="false" {
        requirePermission(arguments.permissions,"APPOINTMENTS.APPOINTMENTS.VIEW");
        requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        return queryExecute("SELECT a.*,p.patient_number,COALESCE(n.first_name,'') first_name,COALESCE(n.last_name,'') last_name,d.name department_name FROM appointments a JOIN patients p ON p.id=a.patient_id AND p.organisation_id=a.organisation_id LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 LEFT JOIN departments d ON d.id=a.department_id AND d.facility_id=a.facility_id WHERE a.id=:id AND a.organisation_id=:org AND a.facility_id=:facility",
            {id={value=arguments.appointmentId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
    }

    public void function cancelAppointment(required numeric organisationId, required numeric facilityId, required numeric userId,
        required numeric appointmentId, required string reason, required array permissions, required boolean isNetworkAdmin,
        required array assignedFacilities) output="false" {
        requirePermission(arguments.permissions,"APPOINTMENTS.APPOINTMENTS.UPDATE"); requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        if (!len(trim(arguments.reason))) throw(type="CareBridge.Validation.Reason",message="A cancellation reason is required.");
        transaction {
            queryExecute("UPDATE appointments SET status='CANCELLED',reason=CONCAT(COALESCE(reason,''),:reason) WHERE id=:id AND organisation_id=:org AND facility_id=:facility AND status NOT IN ('COMPLETED','CANCELLED')",
                {reason={value=" | Cancellation: "&left(arguments.reason,350),cfsqltype="cf_sql_varchar"},id={value=arguments.appointmentId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.organisationId,arguments.facilityId,arguments.userId,"APPOINTMENT_CANCELLED","APPOINTMENT",arguments.appointmentId,"Appointment cancelled: "&arguments.reason);
        }
    }

    public numeric function createQueue(required numeric organisationId, required numeric facilityId, required numeric departmentId,
        required string queueCode, required string queueName, required numeric userId, required array permissions,
        required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        requirePermission(arguments.permissions,"APPOINTMENTS.QUEUES.MANAGE"); requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        var code=ucase(trim(arguments.queueCode)); var label=trim(arguments.queueName); var q=queryNew("new_id","bigint");
        if (!len(code) OR len(code) GT 30 OR !len(label) OR len(label) GT 100) throw(type="CareBridge.Validation.Queue",message="Queue code and name are required.");
        if (arguments.departmentId GT 0) {
            var d=queryExecute("SELECT id FROM departments WHERE id=:id AND organisation_id=:org AND facility_id=:facility AND status='ACTIVE'",{id={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            if (!d.recordCount) throw(type="CareBridge.Validation.Department",message="Select a department belonging to this facility.");
        }
        transaction {
            queryExecute("INSERT INTO queues (organisation_id,facility_id,department_id,queue_code,queue_name,status) VALUES (:org,:facility,:department,:code,:name,'ACTIVE')",
                {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},department={value=arguments.departmentId GT 0 ? arguments.departmentId : javacast("null",""),cfsqltype="cf_sql_bigint",null=arguments.departmentId LTE 0},code={value=code,cfsqltype="cf_sql_varchar"},name={value=label,cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource});
            q=queryExecute("SELECT LAST_INSERT_ID() new_id",{},{datasource=variables.datasource});
            audit(arguments.organisationId,arguments.facilityId,arguments.userId,"QUEUE_CREATED","QUEUE",q.new_id[1],"Queue "&code&" created.");
        }
        return q.new_id[1];
    }

    public query function listQueueEntries(required numeric organisationId, required numeric facilityId, required string workDate,
        required boolean isNetworkAdmin, required array assignedFacilities, required array permissions) output="false" {
        requirePermission(arguments.permissions,"APPOINTMENTS.QUEUES.VIEW"); requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        return queryExecute("SELECT qe.id,qe.queue_number,qe.priority,qe.status,qe.checked_in_at,qe.called_at,qe.completed_at,q.queue_name,q.queue_code,p.patient_number,COALESCE(n.first_name,'') first_name,COALESCE(n.last_name,'') last_name,qe.appointment_id FROM queue_entries qe JOIN queues q ON q.id=qe.queue_id JOIN patients p ON p.id=qe.patient_id AND p.organisation_id=qe.organisation_id LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 WHERE qe.organisation_id=:org AND qe.facility_id=:facility AND qe.checked_in_at>=:startAt AND qe.checked_in_at<DATE_ADD(:startAt,INTERVAL 1 DAY) ORDER BY FIELD(qe.status,'CALLED','IN_SERVICE','WAITING','COMPLETED','CANCELLED'),FIELD(qe.priority,'URGENT','HIGH','NORMAL','LOW'),qe.checked_in_at",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},startAt={value=arguments.workDate&" 00:00:00",cfsqltype="cf_sql_timestamp"}},{datasource=variables.datasource});
    }

    public numeric function checkInAppointment(required numeric organisationId, required numeric facilityId, required numeric userId,
        required numeric appointmentId, required numeric queueId, required array permissions, required boolean isNetworkAdmin,
        required array assignedFacilities) output="false" {
        requirePermission(arguments.permissions,"APPOINTMENTS.QUEUES.MANAGE"); requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        var resultId=0; var ap=queryNew("patient_id,department_id,status"); var q=queryNew("id,queue_code"); var existing=queryNew("id"); var numQ=queryNew("n");
        transaction {
            ap=queryExecute("SELECT patient_id,department_id,status FROM appointments WHERE id=:id AND organisation_id=:org AND facility_id=:facility FOR UPDATE",{id={value=arguments.appointmentId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            if (!ap.recordCount) throw(type="CareBridge.Validation.Appointment",message="Appointment not found in this facility.");
            if (listFindNoCase("CANCELLED,COMPLETED",ap.status[1])) throw(type="CareBridge.Validation.Appointment",message="This appointment cannot be checked in.");
            existing=queryExecute("SELECT id FROM queue_entries WHERE appointment_id=:appointment AND status NOT IN ('CANCELLED','COMPLETED') LIMIT 1",{appointment={value=arguments.appointmentId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            if (existing.recordCount) { resultId=existing.id[1]; }
            else {
                q=queryExecute("SELECT id,queue_code FROM queues WHERE id=:queue AND organisation_id=:org AND facility_id=:facility AND status='ACTIVE' AND (department_id=:department OR department_id IS NULL) FOR UPDATE",{queue={value=arguments.queueId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},department={value=ap.department_id[1],cfsqltype="cf_sql_bigint",null=isNull(ap.department_id[1])}},{datasource=variables.datasource});
                if (!q.recordCount) throw(type="CareBridge.Validation.Queue",message="Choose an active queue compatible with this appointment's department.");
                numQ=queryExecute("SELECT COUNT(*)+1 AS n FROM queue_entries WHERE queue_id=:queue AND checked_in_at>=CURDATE() AND checked_in_at<DATE_ADD(CURDATE(),INTERVAL 1 DAY)",{queue={value=arguments.queueId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
                var queueNo=q.queue_code[1]&"-"&numberFormat(numQ.n[1],"000");
                queryExecute("INSERT INTO queue_entries (organisation_id,facility_id,queue_id,patient_id,appointment_id,queue_number,priority,status) SELECT :org,:facility,:queue,a.patient_id,a.id,:number,'NORMAL','WAITING' FROM appointments a WHERE a.id=:appointment",{org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},queue={value=arguments.queueId,cfsqltype="cf_sql_bigint"},number={value=queueNo,cfsqltype="cf_sql_varchar"},appointment={value=arguments.appointmentId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
                var idq=queryExecute("SELECT LAST_INSERT_ID() new_id",{},{datasource=variables.datasource}); resultId=idq.new_id[1];
                queryExecute("UPDATE appointments SET status='CHECKED_IN' WHERE id=:id",{id={value=arguments.appointmentId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
                audit(arguments.organisationId,arguments.facilityId,arguments.userId,"APPOINTMENT_CHECKED_IN","APPOINTMENT",arguments.appointmentId,"Appointment checked in; queue number "&queueNo&".");
            }
        }
        return resultId;
    }

    public numeric function createWalkIn(required numeric organisationId, required numeric facilityId, required numeric userId,
        required numeric patientId, required numeric queueId, required string priority, required array permissions,
        required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        requirePermission(arguments.permissions,"APPOINTMENTS.QUEUES.MANAGE"); requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        if (!listFindNoCase("LOW,NORMAL,HIGH,URGENT",arguments.priority)) throw(type="CareBridge.Validation.Priority",message="Invalid queue priority.");
        var q=queryExecute("SELECT id,queue_code FROM queues WHERE id=:queue AND organisation_id=:org AND facility_id=:facility AND status='ACTIVE'",{queue={value=arguments.queueId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!q.recordCount) throw(type="CareBridge.Validation.Queue",message="Select an active queue in this facility.");
        var p=queryExecute("SELECT id FROM patients WHERE id=:patient AND organisation_id=:org AND status='ACTIVE'",{patient={value=arguments.patientId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!p.recordCount) throw(type="CareBridge.Validation.Patient",message="Select an active patient in this organisation.");
        var newId=0; var n=queryNew("n");
        transaction {
            queryExecute("SELECT id FROM queues WHERE id=:queue FOR UPDATE",{queue={value=arguments.queueId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            n=queryExecute("SELECT COUNT(*)+1 n FROM queue_entries WHERE queue_id=:queue AND checked_in_at>=CURDATE() AND checked_in_at<DATE_ADD(CURDATE(),INTERVAL 1 DAY)",{queue={value=arguments.queueId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            var queueNo=q.queue_code[1]&"-"&numberFormat(n.n[1],"000");
            queryExecute("INSERT INTO queue_entries (organisation_id,facility_id,queue_id,patient_id,queue_number,priority,status) VALUES (:org,:facility,:queue,:patient,:number,:priority,'WAITING')",{org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},queue={value=arguments.queueId,cfsqltype="cf_sql_bigint"},patient={value=arguments.patientId,cfsqltype="cf_sql_bigint"},number={value=queueNo,cfsqltype="cf_sql_varchar"},priority={value=arguments.priority,cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource});
            var idq=queryExecute("SELECT LAST_INSERT_ID() new_id",{},{datasource=variables.datasource}); newId=idq.new_id[1];
            audit(arguments.organisationId,arguments.facilityId,arguments.userId,"WALK_IN_REGISTERED","QUEUE_ENTRY",newId,"Walk-in registered with queue number "&queueNo&".");
        }
        return newId;
    }

    public void function transitionQueueEntry(required numeric organisationId, required numeric facilityId, required numeric userId,
        required numeric entryId, required string newStatus, required array permissions, required boolean isNetworkAdmin,
        required array assignedFacilities) output="false" {
        requirePermission(arguments.permissions,"APPOINTMENTS.QUEUES.MANAGE"); requireFacility(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        var next=ucase(arguments.newStatus); var allowed=false;
        if (!listFindNoCase("CALLED,IN_SERVICE,COMPLETED,CANCELLED",next)) throw(type="CareBridge.Validation.QueueStatus",message="Invalid queue status.");
        transaction {
            var current=queryExecute("SELECT status FROM queue_entries WHERE id=:id AND organisation_id=:org AND facility_id=:facility FOR UPDATE",{id={value=arguments.entryId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            if (!current.recordCount) throw(type="CareBridge.Validation.QueueEntry",message="Queue entry not found in this facility.");
            var old=current.status[1];
            if (old EQ "WAITING" AND listFindNoCase("CALLED,CANCELLED",next)) allowed=true;
            if (old EQ "CALLED" AND listFindNoCase("IN_SERVICE,WAITING,CANCELLED",next)) allowed=true;
            if (old EQ "IN_SERVICE" AND listFindNoCase("COMPLETED,CANCELLED",next)) allowed=true;
            if (!allowed) throw(type="CareBridge.Validation.QueueTransition",message="That queue status transition is not allowed.");
            queryExecute("UPDATE queue_entries SET status=:status,called_at=CASE WHEN :status='CALLED' THEN CURRENT_TIMESTAMP(3) ELSE called_at END,completed_at=CASE WHEN :status IN ('COMPLETED','CANCELLED') THEN CURRENT_TIMESTAMP(3) ELSE completed_at END WHERE id=:id AND facility_id=:facility",
                {status={value=next,cfsqltype="cf_sql_varchar"},id={value=arguments.entryId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.organisationId,arguments.facilityId,arguments.userId,"QUEUE_"&next,"QUEUE_ENTRY",arguments.entryId,"Queue entry status changed from "&old&" to "&next&".");
        }
    }
}

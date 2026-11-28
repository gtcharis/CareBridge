component output="false" {
    variables.datasource="CareBridgeDSN";
    public any function init(string datasource="CareBridgeDSN") output="false" { variables.datasource=arguments.datasource; return this; }
    private void function requirePermission(required array permissions, required string code) output="false" {
        if (arrayFindNoCase(arguments.permissions,arguments.code) EQ 0) throw(type="CareBridge.Security.Forbidden",message="You do not have permission to perform this action.");
    }
    private void function requireFacility(required numeric facilityId, required array facilities) output="false" {
        var ok=false; for(var f in arguments.facilities) if(val(f.id) EQ arguments.facilityId) ok=true;
        if(!ok) throw(type="CareBridge.Security.FacilityScope",message="The selected facility is not assigned to your account.");
    }
    private void function audit(required numeric orgId, required numeric facilityId, required numeric userId, required string action, required string entityType, required numeric entityId, string description="") output="false" {
        queryExecute("INSERT INTO audit_logs (organisation_id,facility_id,user_id,action,entity_type,entity_id,description) VALUES (:org,:facility,:user,:action,:entity,:entityId,:description)",{
            org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,null=arguments.facilityId LTE 0,cfsqltype="cf_sql_bigint"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"},action={value=arguments.action,cfsqltype="cf_sql_varchar"},entity={value=arguments.entityType,cfsqltype="cf_sql_varchar"},entityId={value=arguments.entityId,cfsqltype="cf_sql_bigint"},description={value=arguments.description,cfsqltype="cf_sql_varchar"}
        },{datasource=variables.datasource});
    }
    public query function listFacilities(required numeric orgId, required numeric userId, required boolean isNetworkAdmin, required array facilities) output="false" {
        if(arguments.isNetworkAdmin) return queryExecute("SELECT id,facility_code,name,facility_type FROM facilities WHERE organisation_id=:org AND status='ACTIVE' ORDER BY name",{org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        var ids=[]; for(var f in arguments.facilities) arrayAppend(ids,val(f.id));
        if(!arrayLen(ids)) return queryNew("id,facility_code,name,facility_type");
        var params={org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}}; var marks=[];
        for(var i=1;i LTE arrayLen(ids);i++){ marks.append(":f#i#"); params["f#i#"]={value=ids[i],cfsqltype="cf_sql_bigint"}; }
        return queryExecute("SELECT id,facility_code,name,facility_type FROM facilities WHERE organisation_id=:org AND status='ACTIVE' AND id IN (#arrayToList(marks)#) ORDER BY name",params,{datasource=variables.datasource});
    }
    public query function listReferrals(required numeric orgId, required numeric facilityId, required boolean isNetworkAdmin, required array facilities, string status="") output="false" {
        var sql="SELECT r.id,r.referral_number,r.patient_id,r.source_facility_id,r.destination_facility_id,r.referral_reason,r.requested_service,r.urgency,r.status,r.requested_at,ps.name AS source_name,pd.name AS destination_name,p.patient_number,CONCAT(COALESCE(n.first_name,''),' ',COALESCE(n.last_name,'')) AS patient_name FROM referrals r JOIN facilities ps ON ps.id=r.source_facility_id JOIN facilities pd ON pd.id=r.destination_facility_id JOIN patients p ON p.id=r.patient_id LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 WHERE r.organisation_id=:org";
        var params={org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},status={value=arguments.status,cfsqltype="cf_sql_varchar"},statusEmpty={value=!len(trim(arguments.status)),cfsqltype="cf_sql_integer"}};
        if(!arguments.isNetworkAdmin){ requireFacility(arguments.facilityId,arguments.facilities); sql &= " AND (r.source_facility_id=:facility OR r.destination_facility_id=:facility)"; }
        sql &= " AND (:statusEmpty=1 OR r.status=:status) ORDER BY r.requested_at DESC,r.id DESC LIMIT 200";
        return queryExecute(sql,params,{datasource=variables.datasource});
    }
    public numeric function createReferral(required numeric orgId, required numeric userId, required numeric facilityId, required boolean isNetworkAdmin, required array facilities, required array permissions, required struct data) output="false" {
        requirePermission(arguments.permissions,"REFERRALS.REFERRALS.CREATE");
        if(!arguments.isNetworkAdmin) requireFacility(arguments.facilityId,arguments.facilities);
        var source=arguments.isNetworkAdmin?val(arguments.data.sourceFacilityId):arguments.facilityId; var dest=val(arguments.data.destinationFacilityId); var patient=val(arguments.data.patientId);
        if(source LTE 0 OR dest LTE 0 OR source EQ dest) throw(type="CareBridge.Validation.ReferralFacilities",message="Select different source and destination facilities.");
        if(!arguments.isNetworkAdmin AND source NEQ arguments.facilityId) throw(type="CareBridge.Security.FacilityScope",message="The source facility must be your active facility.");
        if(!len(trim(arguments.data.reason))) throw(type="CareBridge.Validation.ReferralReason",message="A referral reason is required.");
        var valid=queryExecute("SELECT p.id FROM patients p JOIN facilities fs ON fs.id=:source AND fs.organisation_id=p.organisation_id JOIN facilities fd ON fd.id=:dest AND fd.organisation_id=p.organisation_id WHERE p.id=:patient AND p.organisation_id=:org AND p.status='ACTIVE' AND fs.status='ACTIVE' AND fd.status='ACTIVE'",{source={value=source,cfsqltype="cf_sql_bigint"},dest={value=dest,cfsqltype="cf_sql_bigint"},patient={value=patient,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if(!valid.recordCount) throw(type="CareBridge.Validation.ReferralPatient",message="Patient or facility selection is invalid.");
        var number="REF-" & dateFormat(now(),"yyyymmdd") & "-" & uCase(left(replace(createUUID(),"-","","all"),6)); var id=0;
        transaction {
            queryExecute("INSERT INTO referrals (organisation_id,patient_id,source_facility_id,destination_facility_id,source_encounter_id,referral_number,referral_reason,requested_service,urgency,status,requested_by) VALUES (:org,:patient,:source,:dest,:encounter,:number,:reason,:service,:urgency,'REQUESTED',:user)",{
                org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},patient={value=patient,cfsqltype="cf_sql_bigint"},source={value=source,cfsqltype="cf_sql_bigint"},dest={value=dest,cfsqltype="cf_sql_bigint"},encounter={value=val(arguments.data.sourceEncounterId),null=!len(trim(arguments.data.sourceEncounterId)),cfsqltype="cf_sql_bigint"},number={value=number,cfsqltype="cf_sql_varchar"},reason={value=trim(arguments.data.reason),cfsqltype="cf_sql_longvarchar"},service={value=trim(arguments.data.requestedService),null=!len(trim(arguments.data.requestedService)),cfsqltype="cf_sql_varchar"},urgency={value=listFindNoCase("ROUTINE,URGENT,EMERGENCY",arguments.data.urgency)?uCase(arguments.data.urgency):"ROUTINE",cfsqltype="cf_sql_varchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}
            },{datasource=variables.datasource});
            var q=queryExecute("SELECT LAST_INSERT_ID() AS id",{},{datasource=variables.datasource}); id=q.id[1];
            queryExecute("INSERT INTO referral_events (referral_id,event_type,from_status,to_status,event_notes,performed_by) VALUES (:id,'CREATED',NULL,'REQUESTED','Referral created',:user)",{id={value=id,cfsqltype="cf_sql_bigint"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.orgId,source,arguments.userId,"REFERRAL_CREATED","REFERRAL",id,"Referral " & number & " created");
        }
        return id;
    }
    public void function transitionReferral(required numeric id, required numeric orgId, required numeric userId, required numeric facilityId, required array facilities, required array permissions, required string action, string notes="") output="false" {
        requirePermission(arguments.permissions,"REFERRALS.REFERRALS.MANAGE");
        var q=queryExecute("SELECT * FROM referrals WHERE id=:id AND organisation_id=:org FOR UPDATE",{id={value=arguments.id,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if(!q.recordCount) throw(type="CareBridge.NotFound.Referral",message="Referral not found.");
        if(val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) requireFacility(arguments.facilityId,arguments.facilities);
        if(val(arguments.facilityId) NEQ val(q.source_facility_id[1]) AND val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="You cannot manage this referral from the active facility.");
        var from=q.status[1]; var to=""; var event="";
        switch(uCase(arguments.action)){
            case "ACCEPT": if(!listFindNoCase("REQUESTED,CLARIFICATION_REQUESTED",from)) throw(type="CareBridge.Workflow.InvalidTransition",message="Only requested or clarification-pending referrals can be accepted."); if(val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="Only the destination facility can accept a referral."); to="ACCEPTED"; event="ACCEPTED"; break;
            case "REJECT": if(from NEQ "REQUESTED") throw(type="CareBridge.Workflow.InvalidTransition",message="Only requested referrals can be rejected."); if(val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="Only the destination facility can reject a referral."); to="REJECTED"; event="REJECTED"; break;
            case "CLARIFY": if(!listFindNoCase("REQUESTED,ACCEPTED",from)) throw(type="CareBridge.Workflow.InvalidTransition",message="Clarification cannot be requested at this stage."); if(val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="Only the destination facility can request clarification."); to="CLARIFICATION_REQUESTED"; event="CLARIFICATION_REQUESTED"; break;
            case "COMPLETE": if(from NEQ "ACCEPTED") throw(type="CareBridge.Workflow.InvalidTransition",message="Only accepted referrals can be completed."); if(val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="Only the destination facility can complete a referral."); to="COMPLETED"; event="COMPLETED"; break;
            case "CANCEL": if(!listFindNoCase("REQUESTED,ACCEPTED,CLARIFICATION_REQUESTED",from)) throw(type="CareBridge.Workflow.InvalidTransition",message="This referral can no longer be cancelled."); to="CANCELLED"; event="CANCELLED"; break;
            default: throw(type="CareBridge.Validation.Action",message="Unsupported referral action.");
        }
        transaction {
            queryExecute("UPDATE referrals SET status=:status,accepted_by=IF(:accepted=1,:user,accepted_by),accepted_at=IF(:accepted=1,CURRENT_TIMESTAMP(3),accepted_at),completed_at=IF(:completed=1,CURRENT_TIMESTAMP(3),completed_at) WHERE id=:id AND organisation_id=:org",{status={value=to,cfsqltype="cf_sql_varchar"},accepted={value=to EQ "ACCEPTED",cfsqltype="cf_sql_integer"},completed={value=to EQ "COMPLETED",cfsqltype="cf_sql_integer"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"},id={value=arguments.id,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            queryExecute("INSERT INTO referral_events (referral_id,event_type,from_status,to_status,event_notes,performed_by) VALUES (:id,:event,:from,:to,:notes,:user)",{id={value=arguments.id,cfsqltype="cf_sql_bigint"},event={value=event,cfsqltype="cf_sql_varchar"},from={value=from,cfsqltype="cf_sql_varchar"},to={value=to,cfsqltype="cf_sql_varchar"},notes={value=arguments.notes,null=!len(trim(arguments.notes)),cfsqltype="cf_sql_varchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.orgId,arguments.facilityId,arguments.userId,"REFERRAL_" & event,"REFERRAL",arguments.id,"Referral status changed from " & from & " to " & to);
        }
    }
    public query function listTransfers(required numeric orgId, required numeric facilityId, required boolean isNetworkAdmin, required array facilities, string status="") output="false" {
        var sql="SELECT t.id,t.transfer_number,t.patient_id,t.source_facility_id,t.destination_facility_id,t.transfer_reason,t.status,t.requested_at,fs.name AS source_name,fd.name AS destination_name,p.patient_number,CONCAT(COALESCE(n.first_name,''),' ',COALESCE(n.last_name,'')) AS patient_name FROM patient_transfers t JOIN facilities fs ON fs.id=t.source_facility_id JOIN facilities fd ON fd.id=t.destination_facility_id JOIN patients p ON p.id=t.patient_id LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 WHERE t.organisation_id=:org";
        var params={org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},status={value=arguments.status,cfsqltype="cf_sql_varchar"},statusEmpty={value=!len(trim(arguments.status)),cfsqltype="cf_sql_integer"}};
        if(!arguments.isNetworkAdmin){requireFacility(arguments.facilityId,arguments.facilities);sql &= " AND (t.source_facility_id=:facility OR t.destination_facility_id=:facility)";}
        sql &= " AND (:statusEmpty=1 OR t.status=:status) ORDER BY COALESCE(t.requested_at,t.id) DESC,t.id DESC LIMIT 200";
        return queryExecute(sql,params,{datasource=variables.datasource});
    }
    public numeric function createTransfer(required numeric orgId, required numeric userId, required numeric facilityId, required boolean isNetworkAdmin, required array facilities, required array permissions, required struct data) output="false" {
        requirePermission(arguments.permissions,"TRANSFERS.TRANSFERS.CREATE"); if(!arguments.isNetworkAdmin) requireFacility(arguments.facilityId,arguments.facilities);
        var source=arguments.isNetworkAdmin?val(arguments.data.sourceFacilityId):arguments.facilityId; var dest=val(arguments.data.destinationFacilityId); var patient=val(arguments.data.patientId);
        if(source LTE 0 OR dest LTE 0 OR source EQ dest) throw(type="CareBridge.Validation.TransferFacilities",message="Select different source and destination facilities.");
        if(!arguments.isNetworkAdmin AND source NEQ arguments.facilityId) throw(type="CareBridge.Security.FacilityScope",message="The source facility must be your active facility.");
        if(!len(trim(arguments.data.reason))) throw(type="CareBridge.Validation.TransferReason",message="A transfer reason is required.");
        var valid=queryExecute("SELECT p.id FROM patients p JOIN facilities fs ON fs.id=:source AND fs.organisation_id=p.organisation_id JOIN facilities fd ON fd.id=:dest AND fd.organisation_id=p.organisation_id WHERE p.id=:patient AND p.organisation_id=:org AND p.status='ACTIVE' AND fs.status='ACTIVE' AND fd.status='ACTIVE'",{source={value=source,cfsqltype="cf_sql_bigint"},dest={value=dest,cfsqltype="cf_sql_bigint"},patient={value=patient,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if(!valid.recordCount) throw(type="CareBridge.Validation.TransferPatient",message="Patient or facility selection is invalid.");
        var number="TRF-" & dateFormat(now(),"yyyymmdd") & "-" & uCase(left(replace(createUUID(),"-","","all"),6)); var id=0;
        transaction {
            queryExecute("INSERT INTO patient_transfers (organisation_id,patient_id,source_facility_id,destination_facility_id,source_encounter_id,transfer_number,transfer_reason,clinical_condition_summary,status,requested_by,requested_at) VALUES (:org,:patient,:source,:dest,:encounter,:number,:reason,:summary,'REQUESTED',:user,CURRENT_TIMESTAMP(3))",{org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},patient={value=patient,cfsqltype="cf_sql_bigint"},source={value=source,cfsqltype="cf_sql_bigint"},dest={value=dest,cfsqltype="cf_sql_bigint"},encounter={value=val(arguments.data.sourceEncounterId),null=!len(trim(arguments.data.sourceEncounterId)),cfsqltype="cf_sql_bigint"},number={value=number,cfsqltype="cf_sql_varchar"},reason={value=trim(arguments.data.reason),cfsqltype="cf_sql_longvarchar"},summary={value=trim(arguments.data.clinicalSummary),null=!len(trim(arguments.data.clinicalSummary)),cfsqltype="cf_sql_longvarchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            var q=queryExecute("SELECT LAST_INSERT_ID() AS id",{},{datasource=variables.datasource}); id=q.id[1];
            queryExecute("INSERT INTO transfer_events (patient_transfer_id,event_type,from_status,to_status,event_notes,performed_by) VALUES (:id,'REQUESTED',NULL,'REQUESTED','Transfer requested',:user)",{id={value=id,cfsqltype="cf_sql_bigint"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.orgId,source,arguments.userId,"TRANSFER_REQUESTED","PATIENT_TRANSFER",id,"Transfer " & number & " requested");
        }
        return id;
    }
    public void function transitionTransfer(required numeric id, required numeric orgId, required numeric userId, required numeric facilityId, required array facilities, required array permissions, required string action, string notes="") output="false" {
        requirePermission(arguments.permissions,"TRANSFERS.TRANSFERS.MANAGE");
        var q=queryExecute("SELECT * FROM patient_transfers WHERE id=:id AND organisation_id=:org",{id={value=arguments.id,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if(!q.recordCount) throw(type="CareBridge.NotFound.Transfer",message="Transfer not found.");
        if(val(arguments.facilityId) NEQ val(q.source_facility_id[1]) AND val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="You cannot manage this transfer from the active facility.");
        requireFacility(arguments.facilityId,arguments.facilities);
        var from=q.status[1]; var to=""; var event=""; var stamp="";
        switch(uCase(arguments.action)){
            case "ACCEPT": if(from NEQ "REQUESTED") throw(type="CareBridge.Workflow.InvalidTransition",message="Only requested transfers can be accepted."); if(val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="Only the destination facility can accept a transfer."); to="ACCEPTED"; event="ACCEPTED"; break;
            case "DEPART": if(from NEQ "ACCEPTED") throw(type="CareBridge.Workflow.InvalidTransition",message="Only accepted transfers can depart."); if(val(arguments.facilityId) NEQ val(q.source_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="Only the source facility can record departure."); to="IN_TRANSIT"; event="DEPARTED"; stamp="departed_at"; break;
            case "RECEIVE": if(from NEQ "IN_TRANSIT") throw(type="CareBridge.Workflow.InvalidTransition",message="Only in-transit transfers can be received."); if(val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="Only the destination facility can confirm arrival."); to="RECEIVED"; event="RECEIVED"; stamp="received_at"; break;
            case "COMPLETE": if(from NEQ "RECEIVED") throw(type="CareBridge.Workflow.InvalidTransition",message="Only received transfers can be completed."); if(val(arguments.facilityId) NEQ val(q.destination_facility_id[1])) throw(type="CareBridge.Security.FacilityScope",message="Only the destination facility can complete a transfer."); to="COMPLETED"; event="COMPLETED"; stamp="completed_at"; break;
            case "REJECT": if(from NEQ "REQUESTED") throw(type="CareBridge.Workflow.InvalidTransition",message="Only requested transfers can be rejected."); to="REJECTED"; event="REJECTED"; break;
            case "CANCEL": if(!listFindNoCase("REQUESTED,ACCEPTED",from)) throw(type="CareBridge.Workflow.InvalidTransition",message="This transfer can no longer be cancelled."); to="CANCELLED"; event="CANCELLED"; break;
            default: throw(type="CareBridge.Validation.Action",message="Unsupported transfer action.");
        }
        transaction {
            var updateSql="UPDATE patient_transfers SET status=:status";
            if(to EQ "ACCEPTED") updateSql &= ",accepted_by=:user,accepted_at=CURRENT_TIMESTAMP(3)";
            if(to EQ "RECEIVED") updateSql &= ",received_by=:user,received_at=CURRENT_TIMESTAMP(3)";
            if(to EQ "IN_TRANSIT") updateSql &= ",departed_at=CURRENT_TIMESTAMP(3)";
            if(to EQ "COMPLETED") updateSql &= ",completed_at=CURRENT_TIMESTAMP(3)";
            updateSql &= " WHERE id=:id AND organisation_id=:org";
            queryExecute(updateSql,{status={value=to,cfsqltype="cf_sql_varchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"},id={value=arguments.id,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            queryExecute("INSERT INTO transfer_events (patient_transfer_id,event_type,from_status,to_status,event_notes,performed_by) VALUES (:id,:event,:from,:to,:notes,:user)",{id={value=arguments.id,cfsqltype="cf_sql_bigint"},event={value=event,cfsqltype="cf_sql_varchar"},from={value=from,cfsqltype="cf_sql_varchar"},to={value=to,cfsqltype="cf_sql_varchar"},notes={value=arguments.notes,null=!len(trim(arguments.notes)),cfsqltype="cf_sql_varchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.orgId,arguments.facilityId,arguments.userId,"TRANSFER_" & event,"PATIENT_TRANSFER",arguments.id,"Transfer status changed from " & from & " to " & to);
        }
    }
    public query function getReferral(required numeric id, required numeric orgId) output="false" {
        return queryExecute("SELECT r.*,p.patient_number,CONCAT(COALESCE(n.first_name,''),' ',COALESCE(n.last_name,'')) AS patient_name,fs.name AS source_name,fd.name AS destination_name FROM referrals r JOIN patients p ON p.id=r.patient_id LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 JOIN facilities fs ON fs.id=r.source_facility_id JOIN facilities fd ON fd.id=r.destination_facility_id WHERE r.id=:id AND r.organisation_id=:org",{id={value=arguments.id,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
    }
    public query function getTransfer(required numeric id, required numeric orgId) output="false" {
        return queryExecute("SELECT t.*,p.patient_number,CONCAT(COALESCE(n.first_name,''),' ',COALESCE(n.last_name,'')) AS patient_name,fs.name AS source_name,fd.name AS destination_name FROM patient_transfers t JOIN patients p ON p.id=t.patient_id LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 JOIN facilities fs ON fs.id=t.source_facility_id JOIN facilities fd ON fd.id=t.destination_facility_id WHERE t.id=:id AND t.organisation_id=:org",{id={value=arguments.id,cfsqltype="cf_sql_bigint"},org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
    }
    public query function getReferralEvents(required numeric id) output="false" { return queryExecute("SELECT e.*,CONCAT(u.first_name,' ',u.last_name) AS performed_by_name FROM referral_events e JOIN users u ON u.id=e.performed_by WHERE e.referral_id=:id ORDER BY e.occurred_at,e.id",{id={value=arguments.id,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource}); }
    public query function getTransferEvents(required numeric id) output="false" { return queryExecute("SELECT e.*,CONCAT(u.first_name,' ',u.last_name) AS performed_by_name FROM transfer_events e JOIN users u ON u.id=e.performed_by WHERE e.patient_transfer_id=:id ORDER BY e.occurred_at,e.id",{id={value=arguments.id,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource}); }
    public void function saveHandover(required numeric transferId, required numeric userId, required array permissions, required struct data) output="false" {
        requirePermission(arguments.permissions,"TRANSFERS.TRANSFERS.MANAGE"); if(!len(trim(arguments.data.clinicalSummary))) throw(type="CareBridge.Validation.Handover",message="A clinical handover summary is required.");
        var q=queryExecute("SELECT id,status,organisation_id,source_facility_id FROM patient_transfers WHERE id=:id",{id={value=arguments.transferId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource}); if(!q.recordCount OR !listFindNoCase("ACCEPTED,IN_TRANSIT,RECEIVED",q.status[1])) throw(type="CareBridge.Workflow.Handover",message="Handover can be prepared only for an accepted or active transfer.");
        transaction {
        queryExecute("INSERT INTO clinical_handover_records (patient_transfer_id,handover_type,clinical_summary,medication_summary,outstanding_care,prepared_by) VALUES (:id,'TRANSFER',:summary,:meds,:outstanding,:user)",{id={value=arguments.transferId,cfsqltype="cf_sql_bigint"},summary={value=trim(arguments.data.clinicalSummary),cfsqltype="cf_sql_longvarchar"},meds={value=trim(arguments.data.medicationSummary),null=!len(trim(arguments.data.medicationSummary)),cfsqltype="cf_sql_longvarchar"},outstanding={value=trim(arguments.data.outstandingCare),null=!len(trim(arguments.data.outstandingCare)),cfsqltype="cf_sql_longvarchar"},user={value=arguments.userId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        audit(q.organisation_id[1],q.source_facility_id[1],arguments.userId,"TRANSFER_HANDOVER_PREPARED","PATIENT_TRANSFER",arguments.transferId,"Clinical handover prepared");
        }
    }
}

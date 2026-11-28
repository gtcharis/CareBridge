component output="false" {
 variables.datasource="CareBridgeDSN";
 public any function init(string datasource="CareBridgeDSN") output="false" { variables.datasource=arguments.datasource; return this; }
 private void function requirePermission(required array permissions, required string code) output="false" { if(arrayFindNoCase(arguments.permissions,arguments.code) EQ 0) throw(type="CareBridge.Security.Forbidden",message="You do not have permission to view this information."); }
 private struct function scope(required numeric orgId, required numeric facilityId, required boolean isNetworkAdmin, required array facilities, required string permissionCode, required array permissions) output="false" {
  requirePermission(arguments.permissions,arguments.permissionCode);
  var s={where="",params={org={value=arguments.orgId,cfsqltype="cf_sql_bigint"}}};
  if(arguments.isNetworkAdmin AND arrayFindNoCase(arguments.permissions,"REPORTS.NETWORK.VIEW") GT 0 AND val(arguments.facilityId) LTE 0) return s;
  if(val(arguments.facilityId) LTE 0) throw(type="CareBridge.Workspace.Required",message="Select a facility workspace to view facility information.");
  var allowed=false; for(var f in arguments.facilities) if(val(f.id) EQ val(arguments.facilityId)) allowed=true;
  if(!allowed) throw(type="CareBridge.Security.FacilityScope",message="The selected facility is not assigned to your account.");
  s.where=" AND facility_id=:facility"; s.params.facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}; return s;
 }
 private struct function dateParams(required string dateFrom, required string dateTo) output="false" {
  var a=trim(arguments.dateFrom); var b=trim(arguments.dateTo);
  if(!reFind("^\d{4}-\d{2}-\d{2}$",a)) a=dateFormat(dateAdd("d",-30,now()),"yyyy-mm-dd");
  if(!reFind("^\d{4}-\d{2}-\d{2}$",b)) b=dateFormat(now(),"yyyy-mm-dd");
  if(parseDateTime(a) GT parseDateTime(b)) throw(type="CareBridge.Validation.DateRange",message="The start date must not be after the end date.");
  return {from=a,to=b,params={dateFrom={value=a & " 00:00:00",cfsqltype="cf_sql_timestamp"},dateTo={value=b & " 23:59:59",cfsqltype="cf_sql_timestamp"}}};
 }
 private struct function merge(required struct a, required struct b) output="false" { var x=duplicate(arguments.a); for(var k in arguments.b) x[k]=arguments.b[k]; return x; }
 public struct function getSummary(required numeric orgId, required numeric facilityId, required boolean isNetworkAdmin, required array facilities, required array permissions, required string dateFrom, required string dateTo) output="false" {
  var sc=scope(arguments.orgId,arguments.facilityId,arguments.isNetworkAdmin,arguments.facilities,"REPORTS.FACILITY.VIEW",arguments.permissions); var d=dateParams(arguments.dateFrom,arguments.dateTo); var p=merge(sc.params,d.params); var suffix=sc.where;
  var result={dateFrom=d.from,dateTo=d.to,patients=0,appointments=0,encounters=0,openEncounters=0,invoices=0,invoiced=0,payments=0,collected=0,referrals=0,transfers=0};
  var q=queryExecute("SELECT COUNT(*) n FROM patients WHERE organisation_id=:org AND created_at BETWEEN :dateFrom AND :dateTo",p,{datasource=variables.datasource}); result.patients=q.n[1];
  var q=queryExecute("SELECT COUNT(*) n FROM appointments WHERE organisation_id=:org AND scheduled_start BETWEEN :dateFrom AND :dateTo" & suffix,p,{datasource=variables.datasource}); result.appointments=q.n[1];
  var q=queryExecute("SELECT COUNT(*) n, SUM(status IN ('OPEN','IN_PROGRESS')) open_n FROM encounters WHERE organisation_id=:org AND started_at BETWEEN :dateFrom AND :dateTo" & suffix,p,{datasource=variables.datasource}); result.encounters=q.n[1]; result.openEncounters=isNull(q.open_n[1])?0:q.open_n[1];
  var q=queryExecute("SELECT COUNT(*) n, COALESCE(SUM(total_amount),0) amount FROM invoices WHERE organisation_id=:org AND invoice_date BETWEEN :dateFrom AND :dateTo" & suffix,p,{datasource=variables.datasource}); result.invoices=q.n[1]; result.invoiced=q.amount[1];
  var q=queryExecute("SELECT COUNT(*) n, COALESCE(SUM(amount),0) amount FROM payments WHERE organisation_id=:org AND received_at BETWEEN :dateFrom AND :dateTo AND status='RECORDED'" & suffix,p,{datasource=variables.datasource}); result.payments=q.n[1]; result.collected=q.amount[1];
  var rscope=""; var rp={org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},dateFrom=d.params.dateFrom,dateTo=d.params.dateTo};
  if(len(suffix)){ rscope=" AND (source_facility_id=:facility OR destination_facility_id=:facility)"; rp.facility=sc.params.facility; }
  var q=queryExecute("SELECT COUNT(*) n FROM referrals WHERE organisation_id=:org AND requested_at BETWEEN :dateFrom AND :dateTo" & rscope,rp,{datasource=variables.datasource}); result.referrals=q.n[1];
  var q=queryExecute("SELECT COUNT(*) n FROM patient_transfers WHERE organisation_id=:org AND requested_at BETWEEN :dateFrom AND :dateTo" & rscope,rp,{datasource=variables.datasource}); result.transfers=q.n[1];
  return result;
 }
 public query function getFacilityActivity(required numeric orgId, required numeric facilityId, required boolean isNetworkAdmin, required array facilities, required array permissions, required string dateFrom, required string dateTo) output="false" {
  requirePermission(arguments.permissions,"REPORTS.NETWORK.VIEW"); var d=dateParams(arguments.dateFrom,arguments.dateTo);
  return queryExecute("SELECT f.id,f.facility_code,f.name,(SELECT COUNT(*) FROM appointments a WHERE a.organisation_id=f.organisation_id AND a.facility_id=f.id AND a.scheduled_start BETWEEN :dateFrom AND :dateTo) appointments,(SELECT COUNT(*) FROM encounters e WHERE e.organisation_id=f.organisation_id AND e.facility_id=f.id AND e.started_at BETWEEN :dateFrom AND :dateTo) encounters,(SELECT COUNT(*) FROM invoices i WHERE i.organisation_id=f.organisation_id AND i.facility_id=f.id AND i.invoice_date BETWEEN :dateFrom AND :dateTo) invoices,(SELECT COALESCE(SUM(p.amount),0) FROM payments p WHERE p.organisation_id=f.organisation_id AND p.facility_id=f.id AND p.received_at BETWEEN :dateFrom AND :dateTo AND p.status='RECORDED') collected FROM facilities f WHERE f.organisation_id=:org AND f.status='ACTIVE' ORDER BY f.name",{org={value=arguments.orgId,cfsqltype="cf_sql_bigint"},dateFrom=d.params.dateFrom,dateTo=d.params.dateTo},{datasource=variables.datasource});
 }
 public query function getAuditLogs(required numeric orgId, required numeric facilityId, required boolean isNetworkAdmin, required array facilities, required array permissions, string action="", string entityType="", required string dateFrom, required string dateTo) output="false" {
  var sc=scope(arguments.orgId,arguments.facilityId,arguments.isNetworkAdmin,arguments.facilities,"AUDIT.LOGS.VIEW",arguments.permissions); var d=dateParams(arguments.dateFrom,arguments.dateTo); var p=merge(sc.params,d.params); p.action={value=trim(arguments.action),cfsqltype="cf_sql_varchar"}; p.entity={value=trim(arguments.entityType),cfsqltype="cf_sql_varchar"};
  return queryExecute("SELECT a.id,a.facility_id,COALESCE(f.name,'Network') facility_name,a.user_id,COALESCE(CONCAT(u.first_name,' ',u.last_name),u.username,'System') user_name,a.action,a.entity_type,a.entity_id,a.description,a.occurred_at,a.ip_address FROM audit_logs a LEFT JOIN facilities f ON f.id=a.facility_id LEFT JOIN users u ON u.id=a.user_id WHERE a.organisation_id=:org AND a.occurred_at BETWEEN :dateFrom AND :dateTo" & (len(sc.where)?" AND a.facility_id=:facility":"") & " AND (:action='' OR a.action=:action) AND (:entity='' OR a.entity_type=:entity) ORDER BY a.occurred_at DESC,a.id DESC LIMIT 500",p,{datasource=variables.datasource});
 }
 public query function getAccessLogs(required numeric orgId, required numeric facilityId, required boolean isNetworkAdmin, required array facilities, required array permissions, string accessType="", required string dateFrom, required string dateTo) output="false" {
  var sc=scope(arguments.orgId,arguments.facilityId,arguments.isNetworkAdmin,arguments.facilities,"AUDIT.ACCESS.VIEW",arguments.permissions); var d=dateParams(arguments.dateFrom,arguments.dateTo); var p=merge(sc.params,d.params); p.kind={value=trim(arguments.accessType),cfsqltype="cf_sql_varchar"};
  return queryExecute("SELECT l.id,l.facility_id,COALESCE(f.name,'Network') facility_name,l.patient_id,p.patient_number,CONCAT(COALESCE(n.first_name,''),' ',COALESCE(n.last_name,'')) patient_name,l.user_id,COALESCE(CONCAT(u.first_name,' ',u.last_name),u.username) user_name,l.access_type,l.access_reason,l.accessed_at FROM patient_access_logs l JOIN patients p ON p.id=l.patient_id LEFT JOIN patient_names n ON n.patient_id=p.id AND n.is_current=1 LEFT JOIN users u ON u.id=l.user_id LEFT JOIN facilities f ON f.id=l.facility_id WHERE l.organisation_id=:org AND l.accessed_at BETWEEN :dateFrom AND :dateTo" & (len(sc.where)?" AND l.facility_id=:facility":"") & " AND (:kind='' OR l.access_type=:kind) ORDER BY l.accessed_at DESC,l.id DESC LIMIT 500",p,{datasource=variables.datasource});
 }
}

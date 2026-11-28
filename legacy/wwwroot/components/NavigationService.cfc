component output="false" {
    public any function init() output="false" { return this; }
    public array function getItems(required array permissions, required boolean isNetworkAdmin, string workspaceType="NETWORK") output="false" {
        var items=[]; var canNetworkFacilities=arguments.isNetworkAdmin AND arrayFindNoCase(arguments.permissions,"NETWORK.FACILITIES.VIEW") GT 0;
        var canDepartments=arrayFindNoCase(arguments.permissions,"FACILITIES.DEPARTMENTS.VIEW") GT 0; var canUsers=false;
        if (arguments.isNetworkAdmin AND arguments.workspaceType EQ "NETWORK") canUsers=arrayFindNoCase(arguments.permissions,"NETWORK.USERS.VIEW") GT 0;
        else if (arguments.workspaceType EQ "FACILITY") canUsers=arrayFindNoCase(arguments.permissions,"FACILITIES.USERS.VIEW") GT 0;
        arrayAppend(items,{label="Dashboard",icon="grid",url="index.cfm",active=true,enabled=true,section="Workspace"});
        if (canNetworkFacilities) arrayAppend(items,{label="Facilities",icon="building-2",url="facilities.cfm",active=false,enabled=true,section="Administration"});
        if (canDepartments) arrayAppend(items,{label="Departments",icon="layers",url="departments.cfm",active=false,enabled=true,section="Administration"});
        if (canUsers) arrayAppend(items,{label="Users & access",icon="users",url="users.cfm",active=false,enabled=true,section="Administration"});
        if (arrayFindNoCase(arguments.permissions,"PATIENTS.PATIENTS.VIEW") GT 0) arrayAppend(items,{label="Patients",icon="users-round",url="patients.cfm",active=false,enabled=true,section="Care delivery"});
        if (arrayFindNoCase(arguments.permissions,"APPOINTMENTS.APPOINTMENTS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"APPOINTMENTS.APPOINTMENTS.CREATE") GT 0 OR arrayFindNoCase(arguments.permissions,"APPOINTMENTS.QUEUES.VIEW") GT 0) arrayAppend(items,{label="Appointments & queues",icon="calendar-days",url="appointments.cfm",active=false,enabled=true,section="Care delivery"});
        else arrayAppend(items,{label="Appointments & queues",icon="calendar-days",url="",active=false,enabled=false,section="Care delivery"});
        var canClinical=arrayFindNoCase(arguments.permissions,"CLINICAL.ENCOUNTERS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"CLINICAL.ENCOUNTERS.CREATE") GT 0;
        if (canClinical) arrayAppend(items,{label="Clinical management",icon="stethoscope",url="clinical-worklist.cfm",active=false,enabled=true,section="Care delivery"});
        else arrayAppend(items,{label="Clinical management",icon="stethoscope",url="",active=false,enabled=false,section="Care delivery"});
        var canLab=arrayFindNoCase(arguments.permissions,"LABORATORY.REQUESTS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"LABORATORY.REQUESTS.CREATE") GT 0 OR arrayFindNoCase(arguments.permissions,"LABORATORY.RESULTS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"LABORATORY.SPECIMENS.MANAGE") GT 0;
        if (canLab) arrayAppend(items,{label="Laboratory",icon="flask-conical",url="laboratory.cfm",active=false,enabled=true,section="Care delivery"});
        else arrayAppend(items,{label="Laboratory",icon="flask-conical",url="",active=false,enabled=false,section="Care delivery"});
        if (arrayFindNoCase(arguments.permissions,"LABORATORY.CATALOGUE.MANAGE") GT 0) arrayAppend(items,{label="Laboratory setup",icon="flask-conical",url="laboratory-setup.cfm",active=false,enabled=true,section="Administration"});
        var canPharmacy=arrayFindNoCase(arguments.permissions,"PHARMACY.INVENTORY.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"PHARMACY.INVENTORY.MANAGE") GT 0 OR arrayFindNoCase(arguments.permissions,"PHARMACY.PRESCRIPTIONS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"PHARMACY.PRESCRIPTIONS.CREATE") GT 0;
        if (canPharmacy) arrayAppend(items,{label="Pharmacy & inventory",icon="pill",url="pharmacy.cfm",active=false,enabled=true,section="Operations"});
        else arrayAppend(items,{label="Pharmacy & inventory",icon="pill",url="",active=false,enabled=false,section="Operations"});
        if (arrayFindNoCase(arguments.permissions,"PHARMACY.PRESCRIPTIONS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"PHARMACY.PRESCRIPTIONS.CREATE") GT 0) arrayAppend(items,{label="Prescriptions",icon="clipboard-list",url="prescriptions.cfm",active=false,enabled=true,section="Care delivery"});
        var canBilling=arrayFindNoCase(arguments.permissions,"BILLING.INVOICES.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"BILLING.INVOICES.CREATE") GT 0 OR arrayFindNoCase(arguments.permissions,"BILLING.PAYMENTS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"BILLING.PAYMENTS.RECORD") GT 0;
        if (canBilling) arrayAppend(items,{label="Billing & finance",icon="wallet",url="billing.cfm",active=false,enabled=true,section="Operations"});
        else arrayAppend(items,{label="Billing & finance",icon="wallet",url="",active=false,enabled=false,section="Operations"});
        var canReferrals=arrayFindNoCase(arguments.permissions,"REFERRALS.REFERRALS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"REFERRALS.REFERRALS.CREATE") GT 0 OR arrayFindNoCase(arguments.permissions,"REFERRALS.REFERRALS.MANAGE") GT 0;
        if (canReferrals) arrayAppend(items,{label="Referrals",icon="arrow-right-left",url="referrals.cfm",active=false,enabled=true,section="Operations"});
        var canTransfers=arrayFindNoCase(arguments.permissions,"TRANSFERS.TRANSFERS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"TRANSFERS.TRANSFERS.CREATE") GT 0 OR arrayFindNoCase(arguments.permissions,"TRANSFERS.TRANSFERS.MANAGE") GT 0;
        if (canTransfers) arrayAppend(items,{label="Patient transfers",icon="truck",url="transfers.cfm",active=false,enabled=true,section="Operations"});
        if (arrayFindNoCase(arguments.permissions,"REPORTS.FACILITY.VIEW") GT 0 OR (arguments.isNetworkAdmin AND arrayFindNoCase(arguments.permissions,"REPORTS.NETWORK.VIEW") GT 0)) arrayAppend(items,{label="Reports",icon="chart-no-axes-combined",url="reports.cfm",active=false,enabled=true,section="Governance"});
        if (arrayFindNoCase(arguments.permissions,"AUDIT.LOGS.VIEW") GT 0 OR arrayFindNoCase(arguments.permissions,"AUDIT.ACCESS.VIEW") GT 0) arrayAppend(items,{label="Audit & access history",icon="clipboard-list",url="audit.cfm",active=false,enabled=true,section="Governance"});
        return items;
    }
}

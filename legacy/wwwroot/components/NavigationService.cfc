
component output="false" {

    public any function init() output="false" {
        return this;
    }

    public array function getItems(
        required array permissions,
        required boolean isNetworkAdmin
    ) output="false" {

        var items = [];
        var item = {};
        var canNetworkFacilities = arguments.isNetworkAdmin
            OR arrayFindNoCase(arguments.permissions, "NETWORK.FACILITIES.VIEW") GT 0;
        var canDepartments = arguments.isNetworkAdmin
            OR arrayFindNoCase(arguments.permissions, "FACILITIES.DEPARTMENTS.VIEW") GT 0;
        var canUsers = arguments.isNetworkAdmin
            OR arrayFindNoCase(arguments.permissions, "USERS.USERS.VIEW") GT 0;

        item = {
            label = "Dashboard",
            icon = "grid",
            url = "index.cfm",
            active = true,
            enabled = true,
            section = "Workspace"
        };
        arrayAppend(items, item);

        if (canNetworkFacilities) {
            item = {
                label = "Facilities",
                icon = "building-2",
                url = "facilities.cfm",
                active = false,
                enabled = true,
                section = "Administration"
            };
            arrayAppend(items, item);
        }

        if (canDepartments) {
            item = {
                label = "Departments",
                icon = "layers",
                url = "departments.cfm",
                active = false,
                enabled = true,
                section = "Administration"
            };
            arrayAppend(items, item);
        }

        if (canUsers) {
            item = {
                label = "Users & access",
                icon = "users",
                url = "",
                active = false,
                enabled = false,
                section = "Administration"
            };
            arrayAppend(items, item);
        }

        item = {
            label = "Patients",
            icon = "users-round",
            url = "",
            active = false,
            enabled = false,
            section = "Care delivery"
        };
        arrayAppend(items, item);

        item = {
            label = "Appointments & queues",
            icon = "calendar-days",
            url = "",
            active = false,
            enabled = false,
            section = "Care delivery"
        };
        arrayAppend(items, item);

        item = {
            label = "Clinical management",
            icon = "stethoscope",
            url = "",
            active = false,
            enabled = false,
            section = "Care delivery"
        };
        arrayAppend(items, item);

        item = {
            label = "Laboratory",
            icon = "flask-conical",
            url = "",
            active = false,
            enabled = false,
            section = "Care delivery"
        };
        arrayAppend(items, item);

        item = {
            label = "Pharmacy & inventory",
            icon = "pill",
            url = "",
            active = false,
            enabled = false,
            section = "Operations"
        };
        arrayAppend(items, item);

        item = {
            label = "Billing & finance",
            icon = "wallet",
            url = "",
            active = false,
            enabled = false,
            section = "Operations"
        };
        arrayAppend(items, item);

        item = {
            label = "Referrals & transfers",
            icon = "arrow-left-right",
            url = "",
            active = false,
            enabled = false,
            section = "Operations"
        };
        arrayAppend(items, item);

        item = {
            label = "Reports & audit",
            icon = "chart-no-axes-combined",
            url = "",
            active = false,
            enabled = false,
            section = "Governance"
        };
        arrayAppend(items, item);

        return items;
    }
}


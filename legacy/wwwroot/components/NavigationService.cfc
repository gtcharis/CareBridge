component output="false" {

    public any function init() output="false" {
        return this;
    }

    public array function getItems(required array permissions, required boolean isNetworkAdmin) output="false" {
        var items = [];
        arrayAppend(items, { label = "Dashboard", icon = "grid", url = "index.cfm", active = true, enabled = true });

        if (arguments.isNetworkAdmin OR arrayFindNoCase(arguments.permissions, "FACILITIES.FACILITIES.VIEW") GT 0) {
            arrayAppend(items, { label = "Facilities", icon = "building-2", url = "#", active = false, enabled = false, section = "Administration" });
        }
        if (arguments.isNetworkAdmin OR arrayFindNoCase(arguments.permissions, "USERS.USERS.VIEW") GT 0) {
            arrayAppend(items, { label = "Users & access", icon = "users", url = "#", active = false, enabled = false, section = "Administration" });
        }

        arrayAppend(items, { label = "Patients", icon = "users-round", url = "#", active = false, enabled = false, section = "Care delivery" });
        arrayAppend(items, { label = "Appointments & queues", icon = "calendar-days", url = "#", active = false, enabled = false, section = "Care delivery" });
        arrayAppend(items, { label = "Clinical management", icon = "stethoscope", url = "#", active = false, enabled = false, section = "Care delivery" });
        arrayAppend(items, { label = "Laboratory", icon = "flask-conical", url = "#", active = false, enabled = false, section = "Care delivery" });
        arrayAppend(items, { label = "Pharmacy & inventory", icon = "pill", url = "#", active = false, enabled = false, section = "Operations" });
        arrayAppend(items, { label = "Billing & finance", icon = "wallet", url = "#", active = false, enabled = false, section = "Operations" });
        arrayAppend(items, { label = "Referrals & transfers", icon = "arrow-left-right", url = "#", active = false, enabled = false, section = "Operations" });
        arrayAppend(items, { label = "Reports & audit", icon = "chart-no-axes-combined", url = "#", active = false, enabled = false, section = "Governance" });

        return items;
    }
}

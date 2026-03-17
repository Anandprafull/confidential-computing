package policy
default allow = false
allow if {
    input.tee_type == "mock"
    input.tenant_id != ""
}

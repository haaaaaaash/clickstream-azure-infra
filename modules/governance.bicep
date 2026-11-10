// governance.bicep - house rules for the resource group.
// 1) Policy: every resource must carry an "env" tag and "project=clickstream".
// 2) Lock: CanNotDelete on the resource group (destroy.sh removes it first).

param project string

// Built-in policy definitions
var requireTag = '871b6d14-10aa-478d-b590-94f262ecfa99'          // Require a tag on resources
var requireTagAndValue = '1e30110a-5ceb-460c-a204-c1c3969c6d62'  // Require a tag and its value on resources

resource requireEnvTag 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 'require-tag-env'
  properties: {
    displayName: 'Require tag: env'
    policyDefinitionId: tenantResourceId('Microsoft.Authorization/policyDefinitions', requireTag)
    parameters: {
      tagName: { value: 'env' }
    }
  }
}

resource requireProjectTag 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 'require-tag-project'
  properties: {
    displayName: 'Require tag: project=${project}'
    policyDefinitionId: tenantResourceId('Microsoft.Authorization/policyDefinitions', requireTagAndValue)
    parameters: {
      tagName: { value: 'project' }
      tagValue: { value: project }
    }
  }
}

resource lock 'Microsoft.Authorization/locks@2020-05-01' = {
  name: 'lock-nodelete'
  properties: {
    level: 'CanNotDelete'
        notes: 'Protects the clickstream foundation. Remove via scripts/99_destroy.sh.'
  }
}

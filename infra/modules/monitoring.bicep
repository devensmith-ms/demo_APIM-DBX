param name string
param location string
param tags object

module workspace 'br/public:avm/res/operational-insights/workspace:0.16.2' = {
  name: '${name}-logs'
  params: {
    name: 'log-${name}-demo'
    location: location
    tags: tags
    enableTelemetry: false
    skuName: 'PerGB2018'
    dataRetention: 30
    dailyQuotaGb: '1'
    forceCmkForQuery: false
    features: {
      disableLocalAuth: true
      enableLogAccessUsingOnlyResourcePermissions: true
    }
  }
}

module appInsights 'br/public:avm/res/insights/component:0.8.0' = {
  name: '${name}-insights'
  params: {
    name: 'appi-${name}-demo'
    location: location
    tags: tags
    enableTelemetry: false
    workspaceResourceId: workspace.outputs.resourceId
    kind: 'web'
    applicationType: 'web'
  }
}

output workspaceResourceId string = workspace.outputs.resourceId
output appInsightsResourceId string = appInsights.outputs.resourceId

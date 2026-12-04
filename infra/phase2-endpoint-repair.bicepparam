using './phase2-endpoint-repair.bicep'

param environmentName = readEnvironmentVariable('AZURE_ENV_NAME')
param location = readEnvironmentVariable('AZURE_LOCATION')
param prefix = readEnvironmentVariable('PREFIX')
param owner = readEnvironmentVariable('OWNER_TAG')

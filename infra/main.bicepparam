using './main.bicep'

param environmentName = readEnvironmentVariable('AZURE_ENV_NAME')
param location = readEnvironmentVariable('AZURE_LOCATION')
param prefix = readEnvironmentVariable('PREFIX', 'advmcp')
param owner = readEnvironmentVariable('OWNER_TAG')
param operatorObjectId = readEnvironmentVariable('OPERATOR_OBJECT_ID')
param jumpboxAdminPassword = readEnvironmentVariable('JUMPBOX_ADMIN_PASSWORD')

using './phase1-access.bicep'

param environmentName = readEnvironmentVariable('AZURE_ENV_NAME')
param location = readEnvironmentVariable('AZURE_LOCATION')
param prefix = readEnvironmentVariable('PREFIX')
param owner = readEnvironmentVariable('OWNER_TAG')
param keyVaultName = readEnvironmentVariable('AZURE_KEY_VAULT_NAME')
param operatorObjectId = readEnvironmentVariable('OPERATOR_OBJECT_ID')
param expectedVaultIp = readEnvironmentVariable('KEY_VAULT_PRIVATE_IP')
param bootstrapAdminPassword = readEnvironmentVariable('BOOTSTRAP_ADMIN_PASSWORD')

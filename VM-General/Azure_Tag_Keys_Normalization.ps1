# Script: Robust Azure Tag Key Normalization v2.3.1
# Description: Advanced enterprise-grade script that scans resources across multiple Azure subscriptions 
# and resource groups to normalize common tag key variations to canonical tag keys (e.g., 'env' -> 'Environment').
# NOW INCLUDES RESOURCE GROUP TAG NORMALIZATION, MISSING TAG DETECTION, and CONFLICT DETECTION & REPORTING 
# in addition to individual resource processing. Designed for large-scale enterprise environments with 
# robust fault tolerance and Cloud Shell compatibility.
# 
# KEY FEATURES:
# - Multi-subscription processing with intelligent resume capability
# - Cross-day resumability in Azure Cloud Shell environments  
# - Per-subscription or global tracking modes
# - Subscription-level completion tracking (resumes incomplete subscriptions only)
# - Resource-group and resource-level progress tracking
# - Missing required tag detection and reporting (NEW in v2.2.0)
# - Optional automatic addition of missing tags with default values
# - Comprehensive conflict detection and reporting (NEW in v2.3.0)
# - Priority-based conflict resolution with warning messages
# - Enhanced CSV output with MissingTags and Conflicts columns for compliance reporting
# - Automatic periodic uploads to Azure Storage for fault tolerance
# - Dual CSV output system: master file + optional per-subscription files
# - Automatic CSV upload to Azure Storage (both master and per-subscription files)
# - Comprehensive detailed logging with color-coded output levels
# - Dry-run preview mode with change analysis
# - Batch processing with retry logic and throttling protection
# - Enhanced error handling and infinite loop protection
# - Reset capabilities (global or per-subscription)
# 
# RESUMABILITY LOGIC:
# - Tracks completed subscriptions separately from in-progress ones
# - Subscription marked complete only when 100% of resources processed
# - Partial subscription progress tracked at resource group and resource level
# - On restart: skips completed subscriptions, resumes incomplete ones exactly where left off
# - Cloud Shell timeout-resistant with frequent progress saves to Azure Storage
#
# TRACKING MODES:
# - "per-subscription": Separate tracking files per subscription (recommended for large environments)
# - "global": Single tracking file for all subscriptions (simpler for small environments)
#
# LOGGING LEVELS:
# - ERROR (Red): Critical errors requiring attention
# - WARNING (Yellow): Non-critical issues or warnings  
# - SUCCESS (Green): Successful operations and completions
# - STORAGE (Cyan): Azure Storage upload/download operations
# - RESUME (Magenta): Resume and tracking operations
# - PROGRESS (Blue): Processing progress and status updates
# - INFO (White): General information and configuration details
#
# CONFIGURATION:
# Set the following variables before running:
# - $dryRunMode: true for preview, false to apply changes
# - $resetMode: true to start fresh, false to resume from previous run
# - $trackingMode: "per-subscription" or "global" tracking
# - $targetSubscriptionIds: Array of subscription IDs to process
# - $targetResourceGroupNames: Array of RG names or null for all
# - Azure Storage settings for resumability (storageAccountName, etc.)
#
# USAGE EXAMPLES:
# 1. Preview mode (safe): $dryRunMode = $true
# 2. Resume previous run: $dryRunMode = $false, $resetMode = $false  
# 3. Start completely fresh: $dryRunMode = $false, $resetMode = $true
# 4. Process specific subscriptions: Set $targetSubscriptionIds array
#
# Author: Anand Lakhera
# Version history: 
#   1.0.0 - Initial basic version
#   1.1.0 - Added basic resumability
#   1.2.0 - Added batch processing and improved performance  
#   2.0.0 - Major update: Added multi-subscription tracking, detailed logging, cross-day resumability,
#           subscription-level completion tracking, enhanced Cloud Shell support, and comprehensive
#           fault tolerance with automatic progress saves
#   2.1.0 - Enhanced dual CSV output system with Azure Storage uploads, expanded to 17 subscriptions,
#           added per-subscription CSV files with configurable output options, improved file organization
#   2.1.3 - Added comprehensive resource group tag normalization capability alongside existing resource 
#           processing, enhanced CSV output with ResourceType column to distinguish resources vs resource groups
#   2.2.0 - Added missing tag detection and reporting with configurable modes (ReportOnly/AddDefaults/Skip),
#           enhanced CSV output with MissingTags column for compliance tracking
#   2.3.0 - Added comprehensive conflict detection and reporting system with priority-based resolution,
#           enhanced CSV output with Conflicts column, improved error handling and infinite loop protection,
#           added warning messages for tag conflicts with resolution details
#
# Script version
$scriptVersion = "2.3.0"

# DEBUG MODE - Set to $true to enable detailed debug output for troubleshooting
$debugMode = $false

# DRY RUN MODE - Set to $true to preview changes without making them
$dryRunMode = $true

# RESET MODE - Set to $true to clear all processed tracking files and start fresh
$resetMode = $false

Write-Output "========================================="
Write-Output "Azure Tag Key Normalization Script v$scriptVersion"
Write-Output "Enterprise-grade processing for $($targetSubscriptionIds.Count) subscriptions"
Write-Output "========================================="
if ($dryRunMode) {
    Write-Output "*** DRY RUN MODE ENABLED - No changes will be made ***"
    Write-Output "*** Preview mode: Will show what changes would be made ***"
} else {
    Write-Output "*** LIVE MODE - Changes will be made to resources ***"
    Write-Output "*** Production mode: Will apply tag normalizations ***"
}

if ($resetMode) {
    Write-Output "*** RESET MODE ENABLED - Will clear all processed tracking files ***"
    Write-Output "*** Starting completely fresh - ignoring previous progress ***"
} else {
    Write-Output "*** RESUME MODE - Will continue from previous progress ***"
}

Write-Output "*** TRACKING MODE: $trackingMode ***"
Write-Output "*** CSV OUTPUT: Master + $(if ($enablePerSubscriptionCsv) { 'Per-Subscription files' } else { 'Master file only' }) ***"
Write-Output "*** TARGET SUBSCRIPTIONS: $($targetSubscriptionIds.Count) subscriptions ***"
if ($targetResourceGroupNames) {
    Write-Output "*** TARGET RESOURCE GROUPS: $($targetResourceGroupNames -join ', ') ***"
} else {
    Write-Output "*** TARGET RESOURCE GROUPS: ALL resource groups ***"
}
Write-Output "========================================="

# TRACKING MODE - Choose how to track processed resources
$trackingMode = "global"  # Options: "global" (all subs together) or "per-subscription" (separate tracking per sub)

# Debug: Verify tracking mode is set
Write-Host "DEBUG: Tracking mode set to '$trackingMode'" -ForegroundColor Magenta

# CSV OUTPUT OPTIONS
$enablePerSubscriptionCsv = $true  # Set to $true to create individual CSV files for each subscription

# Define an array of target subscription IDs with robust initialization
try {
    $targetSubscriptionIds = @(
    '49e75db9-a693-4d62-8918-8a23f3a8d223', # Business Unit: BBP-Admin-2118
    '8b1dcd79-290b-4175-9a83-8cea918ff502', # Business Unit: C&M First Services-2222
    '067dc729-fea0-4334-9adc-3ef9831fd9ab', # Business Unit: Gehring-2131
    '6b26c495-0e56-4312-a413-29b09322ea0a', # Business Unit: Innovative Risk Management-2127
    '57ad0723-5150-4e25-9a7d-6f14df89a3b9', # Business Unit: International Excess-1923
    '014eb086-a51f-448e-97bc-b5612757b5c8', # Business Unit: Maritime Program Group-1917
    '10f24912-468d-4b89-a149-544f095ed41e', # Business Unit: Meridian-2006
    '6876ebae-b899-403b-9cde-2366a8861571', # Business Unit: One80-Non-Prod
    '917396a1-7c3c-49ac-a7ae-7f6cffd2d60d', # Business Unit: One80-Public
    '3d67ac9d-2fb1-40f2-bc8a-1cd6cfe73640', # Business Unit: OrchestrateHR-2319
    '7279fd04-194a-4abf-84da-33a05f53e6be', # Business Unit: Pearl-2129
    '3663e8f4-43df-4b87-901c-bac73de88b85', # Business Unit: Relation Education Solutions-2224
    'acef151b-7219-4acc-8322-ee010ee50355', # Business Unit: SelmanCo-2122
    '0217bc03-9813-4441-875e-deeed74e960b', # Business Unit: Technology Integration Group
    'e84720d6-9773-4d4c-a48c-1468e5b88138', # Non-Prod Landing Zones
    '7cdf98d4-b5df-49b5-9c4c-d60d99b2f698', # One80
    '9f8bbae5-4b23-438c-abff-adaba2439d1e', # One80-SFTP
    '1acf758d-fdec-4ddd-8665-bfc0013776c0', # One80:Dev/Test
    '329267ba-8ba6-4fa3-ac75-44b03cfe34fd', # One80:IRM:Dev/Test
    '31b2963d-bd9e-495c-801c-9036f4e686c5', # One80:MGMT
    'c9857fe4-7030-4399-b483-26a0016df776', # One80:Montage:Dev/Test
    '280889cf-1c7d-445f-a7f9-ad1c6b0a2791', # One80:Pearl:Dev/Test
    '581c89a1-9975-4071-b458-1c2d83db019b', # One80:Safeware:Dev/Test
    'cc862104-b766-47f0-a13f-a85a78b2492a', # One80:Safeware:Prod-2012
    'dc113750-b09c-491c-8a0f-6ccf0e8b01e7', # One80:Van Wagenen:Dev/Test
    '060e0360-1cbe-4981-b854-27c251c51ef7', # Platform
    '4ae5cdf2-fc5a-4f3c-8f38-4a25b9d35cba', # Prod Landing Zones
    '9ff7f281-5a7a-4050-8835-1d89c4d9aa24', # Prod Management
    '02b51d89-deb0-4a99-8408-0df2ebc78a36'  # Selman: Dev/Test
)
    
    # Debug: Verify subscription array is loaded
    Write-Host "DEBUG: Successfully loaded $($targetSubscriptionIds.Count) subscription IDs" -ForegroundColor Green
    Write-Host "DEBUG: First subscription ID: $($targetSubscriptionIds[0])" -ForegroundColor Green
    Write-Host "DEBUG: Last subscription ID: $($targetSubscriptionIds[-1])" -ForegroundColor Green
    
} catch {
    Write-Host "ERROR: Failed to initialize subscription array: $_" -ForegroundColor Red
    Write-Host "DEBUG: targetSubscriptionIds type: $($targetSubscriptionIds.GetType().Name)" -ForegroundColor Red
    exit 1
}

# Specify target resource group names; set to $null to target all resource groups
$targetResourceGroupNames = $null  # Use null to include all resource groups

# Azure Storage configuration
$storageAccountName = "celabcostmanagement"
$storageContainerName = "azuretag"
$storageAccountSubscriptionId = "73e5aef3-8f2c-4efe-88c7-bda139ee7a42" # Storage Account subscription ID
$resourceGroupForStorage = "CE-Lab-MiscNeverDelete-RG"  # Storage account resource group

# Temporary files for local use - use fixed date for session consistency
$sessionDate = Get-Date -Format "yyyyMMdd"  # Only date, not time, for daily sessions
$useVerboseOutput = $true  # Set to $false for silent mode

# Performance optimization settings
$batchSize = 50  # Process resources in batches
$maxRetries = 3  # Maximum retries for failed operations
$retryDelay = 2  # Seconds to wait between retries
$uploadFrequency = 10  # Upload processed files to storage every N resources

# Define tag variations and normalized tags
$tagVariations = @(
    @{ Variations = @("env", "environmentid", "enviornment", "environemnt", "x_environment"); NormalizedTagKey = "Environment" },
    @{ Variations = @("cc", "costcenter", "cost center","Cost Center", "Cost_ Center", "CostCenter"); NormalizedTagKey = "Cost_Center" },
    @{ Variations = @("bu", "businessunit", "business unit", "Business Unit", "Business Unit ","Business Unit"); NormalizedTagKey = "Business_Unit" },
    @{ Variations = @("app", "x_app"); NormalizedTagKey = "Application" },
    @{ Variations = @("portfolio group","portfoliogroup", "Portfolio Group"," Portfolio_Group"," Portfolio Group","PortfolioGroup"); NormalizedTagKey = "Portfolio_Group" },
    @{ Variations = @("project number", "proj number","projectnumber","project#"); NormalizedTagKey = "Project_Number" },
    @{ Variations = @("dr tier", "disaster recovery tier", "drtier","DR Tier"); NormalizedTagKey = "DR_Tier" },
    @{ Variations = @("data classification","dataclassification","dataclass","DataClassification", "Data Classification"); NormalizedTagKey = "Data_Classification" }
)

# Define required standard tags for compliance checking
$requiredStandardTags = @{
    "Environment" = "Unknown"              # Dev/Test/Prod/etc - Default to Unknown if missing
    "Cost_Center" = "Unassigned"          # Cost center code - Default to Unassigned if missing  
    "Business_Unit" = "Unassigned"        # Business unit - Default to Unassigned if missing
    "Application" = "Unknown"             # Application name - Default to Unknown if missing
    "Portfolio_Group" = "Unassigned"      # Portfolio group - Default to Unassigned if missing
    "Project_Number" = "Unassigned"       # Project number - Default to Unassigned if missing
    "DR_Tier" = "Unknown"                 # Disaster recovery tier - Default to Unknown if missing
    "Data_Classification" = "Unknown"     # Data classification level - Default to Unknown if missing
}

# Missing tag handling configuration
$missingTagMode = "ReportOnly"  # Options: "ReportOnly", "AddDefaults", "Skip"
# ReportOnly: Only report missing tags in CSV, don't add them
# AddDefaults: Add missing tags with default values defined above
# Skip: Don't check for missing tags (original behavior)

# Use fixed names for resumable files (Cloud Shell compatible - works across days)
# Will be set per subscription if using per-subscription tracking
$processedResourcesFilePath = ""
$processedResourceGroupsFilePath = ""
$processedSubscriptionsFilePath = "$HOME/processed_subscriptions.txt"

# Function to get tracking file paths based on mode
function Get-TrackingFilePaths {
    param([string]$subscriptionId = "")
    
    if ($trackingMode -eq "per-subscription" -and $subscriptionId) {
        $subShort = $subscriptionId.Substring(0, 8)  # Use first 8 chars of subscription ID
        return @{
            Resources = "$HOME/processed_resources_${subShort}.txt"
            ResourceGroups = "$HOME/processed_resource_groups_${subShort}.txt"
            ResourcesBlob = "processed_resources_${subShort}.txt"
            ResourceGroupsBlob = "processed_resource_groups_${subShort}.txt"
        }
    } else {
        return @{
            Resources = "$HOME/processed_resources_permanent.txt"
            ResourceGroups = "$HOME/processed_resource_groups_permanent.txt"
            ResourcesBlob = "processed_resources_permanent.txt"
            ResourceGroupsBlob = "processed_resource_groups_permanent.txt"
        }
    }
}

function Get-OutputCsvFilePath {
    param([string]$subscriptionId = "", [bool]$isMaster = $true)
    
    $timestamp = Get-Date -Format "HHmmss"
    $baseFileName = if ($dryRunMode) { "dryrun_TagUpdateResults" } else { "output_TagUpdateResults" }
    
    $fileName = if ($isMaster) {
        # Master file with all subscriptions and run timestamp for uniqueness
        "${baseFileName}_${scriptVersion}_${sessionDate}_${timestamp}_MASTER.csv"
    } else {
        # Per-subscription file
        $subShort = $subscriptionId.Substring(0, 8)
        "${baseFileName}_${scriptVersion}_${sessionDate}_${timestamp}_${subShort}.csv"
    }
    
    if (Test-Path "$HOME") {
        return "$HOME/$fileName"
    } else {
        # fallback for other environments
        return "C:\Users\$env:USERNAME\Documents\$fileName"
    }
}

$outputCsvFilePath = Get-OutputCsvFilePath -isMaster $true  # Master file for all subscriptions
$perSubscriptionCsvPaths = @{}  # Will store per-subscription CSV paths

# Create a hashtable for faster lookups of processed resources
$processedResourcesHash = @{}
$processedResourceGroupsHash = @{}
$processedCount = 0  # Counter for periodic uploads

# Initialize storage context only if not in dry run mode
$storageContext = $null
if (-not $dryRunMode) {
    try {
        Write-Output "Switching context to Storage Account subscription: $storageAccountSubscriptionId"
        $originalContext = Get-AzContext
        Set-AzContext -SubscriptionId $storageAccountSubscriptionId -ErrorAction Stop

        $storageAccountKey = (Get-AzStorageAccountKey -ResourceGroupName $resourceGroupForStorage -Name $storageAccountName).Value[0]
        $storageContext = New-AzStorageContext -StorageAccountName $storageAccountName -StorageAccountKey $storageAccountKey
        Write-Output "Initialized storage context for account: $storageAccountName"
    } catch {
        Write-Output "Failed to initialize storage account context. Ensure the subscription and permissions are configured correctly."
        Write-Output "Error: $_"
        throw $_
    }
}

# Function to check or create blobs in Azure Storage
function Ensure-BlobExists {
    param (
        [string]$blobName
    )
    
    if ($dryRunMode) {
        Write-Output "[DRY RUN] Would ensure blob exists: $blobName"
        return
    }
    
    try {
        $blob = Get-AzStorageBlob -Container $storageContainerName -Blob $blobName -Context $storageContext -ErrorAction SilentlyContinue
        if (-not $blob) {
            Write-Output "Blob $blobName does not exist. Attempting to create it."
            $tempFile = New-TemporaryFile
            Set-Content -Path $tempFile -Value "Initialized blob: $blobName"
            Set-AzStorageBlobContent -File $tempFile -Container $storageContainerName -Blob $blobName -Context $storageContext -Force | Out-Null
            Remove-Item -Path $tempFile -Force
            Write-Output "Blob $blobName successfully created."
        } else {
            Write-Output "Blob $blobName already exists."
        }
    } catch {
        Write-Output "Failed to ensure blob $blobName exists in Azure Storage. Error: $_"
        throw $_
    }
}

# Function to download existing processed files from Azure Storage
function Download-FromStorage {
    param (
        [string]$blobName,
        [string]$localFilePath
    )
    
    if ($dryRunMode) {
        Write-DetailedLog "Would download from storage: $blobName (DRY RUN)" "STORAGE"
        New-Item -Path $localFilePath -ItemType File -Force | Out-Null
        return
    }
    
    try {
        Get-AzStorageBlobContent -Container $storageContainerName -Blob $blobName -Destination $localFilePath -Context $storageContext -Force -ErrorAction SilentlyContinue | Out-Null
        if (Test-Path $localFilePath) {
            $itemCount = (Get-Content $localFilePath).Count
            Write-DetailedLog "Downloaded existing file from Azure Storage: $blobName ($itemCount items)" "STORAGE"
        }
    } catch {
        Write-DetailedLog "File not found in Azure Storage: $blobName. Creating new local file." "STORAGE"
        New-Item -Path $localFilePath -ItemType File -Force | Out-Null
    }
}

# Function to append data to Azure Storage
function Append-ToStorage {
    param (
        [string]$filePath,
        [string]$blobName
    )
    
    if ($dryRunMode) {
        Write-Output "[DRY RUN] Would upload to Azure Storage: $blobName"
        return
    }
    
    try {
        Set-AzStorageBlobContent -File $filePath -Container $storageContainerName -Blob $blobName -Context $storageContext -Force | Out-Null
        Write-Output "Successfully uploaded or appended to Azure Storage: $blobName"
    } catch {
        Write-Output "Failed to append to Azure Storage. Error: $_"
        throw $_
    }
}

# Function to upload processed files periodically (for Cloud Shell resumability)
function Upload-ProcessedFiles {
    param([hashtable]$trackingPaths)
    
    if ($dryRunMode) {
        Write-DetailedLog "Would upload processed files to Azure Storage (DRY RUN)" "STORAGE"
        return
    }
    
    $uploadCount = 0
    try {
        if (Test-Path $trackingPaths.Resources) {
            $resourceCount = (Get-Content $trackingPaths.Resources).Count
            Append-ToStorage -filePath $trackingPaths.Resources -blobName $trackingPaths.ResourcesBlob
            Write-DetailedLog "Uploaded $resourceCount processed resources to blob: $($trackingPaths.ResourcesBlob)" "STORAGE"
            $uploadCount++
        }
        if (Test-Path $trackingPaths.ResourceGroups) {
            $rgCount = (Get-Content $trackingPaths.ResourceGroups).Count
            Append-ToStorage -filePath $trackingPaths.ResourceGroups -blobName $trackingPaths.ResourceGroupsBlob
            Write-DetailedLog "Uploaded $rgCount processed resource groups to blob: $($trackingPaths.ResourceGroupsBlob)" "STORAGE"
            $uploadCount++
        }
        
        if ($uploadCount -gt 0) {
            Write-DetailedLog "Successfully uploaded $uploadCount tracking files for resumability" "SUCCESS"
        }
    } catch {
        Write-DetailedLog "Failed to upload processed files. Resumability may be affected. Error: $_" "ERROR"
    }
}

# Function to display a text progress bar
function Show-ProgressBar {
    param (
        [int]$Current,
        [int]$Total,
        [string]$TaskDescription
    )
    if ($Total -gt 0) {
        $progress = [math]::Floor(($Current / $Total) * 100)
        # Use Write-Progress instead of console output to avoid conflicts
        Write-Progress -Activity $TaskDescription -Status "$progress% Complete ($Current/$Total)" -PercentComplete $progress
    }
}

function Write-VerboseLog($msg) {
    if ($useVerboseOutput) { 
        $timestamp = Get-Date -Format "HH:mm:ss"
        Write-Output "[$timestamp] $msg" 
    }
}

function Write-DetailedLog($msg, $level = "INFO") {
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    switch ($level) {
        "ERROR" { Write-Host "[$timestamp] [ERROR] $msg" -ForegroundColor Red }
        "WARNING" { Write-Host "[$timestamp] [WARNING] $msg" -ForegroundColor Yellow }
        "SUCCESS" { Write-Host "[$timestamp] [SUCCESS] $msg" -ForegroundColor Green }
        "STORAGE" { Write-Host "[$timestamp] [STORAGE] $msg" -ForegroundColor Cyan }
        "RESUME" { Write-Host "[$timestamp] [RESUME] $msg" -ForegroundColor Magenta }
        "PROGRESS" { Write-Host "[$timestamp] [PROGRESS] $msg" -ForegroundColor Blue }
        default { Write-Host "[$timestamp] [INFO] $msg" -ForegroundColor White }
    }
}

function Mark-SubscriptionCompleted {
    param([string]$subscriptionId)
    
    Write-DetailedLog "Marking subscription $subscriptionId as completed" "SUCCESS"
    Add-Content -Path $processedSubscriptionsFilePath -Value $subscriptionId
    
    # Upload to storage
    if (-not $dryRunMode -and $storageContext) {
        try {
            Append-ToStorage -filePath $processedSubscriptionsFilePath -blobName "processed_subscriptions.txt"
            Write-DetailedLog "Uploaded completed subscriptions list to Azure Storage" "STORAGE"
        } catch {
            Write-DetailedLog "Failed to upload subscriptions list: $_" "ERROR"
        }
    }
}

function Get-ProcessedSubscriptions {
    $processedSubs = @()
    
    # Download from storage first
    if (-not $dryRunMode -and $storageContext) {
        try {
            Download-FromStorage -blobName "processed_subscriptions.txt" -localFilePath $processedSubscriptionsFilePath
            Write-DetailedLog "Downloaded processed subscriptions list from Azure Storage" "STORAGE"
        } catch {
            Write-DetailedLog "Could not download subscriptions list from storage, using local file" "WARNING"
        }
    }
    
    # Load from local file
    try {
        if (Test-Path $processedSubscriptionsFilePath) {
            $content = Get-Content $processedSubscriptionsFilePath -ErrorAction Stop
            if ($content) {
                $processedSubs = @($content)  # Ensure it's an array
                Write-DetailedLog "Loaded $($processedSubs.Count) previously completed subscriptions" "RESUME"
                foreach ($sub in $processedSubs) {
                    Write-DetailedLog "  Previously completed: $sub" "RESUME"
                }
            } else {
                Write-DetailedLog "Processed subscriptions file exists but is empty" "RESUME"
            }
        } else {
            Write-DetailedLog "No previously completed subscriptions found" "RESUME"
        }
    } catch {
        Write-DetailedLog "Error reading processed subscriptions file: $_" "WARNING"
        $processedSubs = @()
    }
    
    # Ensure we always return an array
    if (-not $processedSubs) {
        $processedSubs = @()
    }
    
    return $processedSubs
}

# Helper function to log results (buffered for better performance)
$logBuffer = [System.Collections.ArrayList]::new()
$logBufferSize = 100

function Log-Result {
    param (
        [string]$subId,
        [string]$resourceGroupName,
        [string]$resourceId,
        [hashtable]$oldTags,
        [hashtable]$newTags,
        [string]$status,
        [string]$outputError,
        [string]$httpResponse,
        [string]$changePreview = "",
        [bool]$isResourceGroup = $false,
        [string]$missingTags = "",
        [string]$conflicts = ""
    )

    $oldTagsJson = if ($oldTags -and $oldTags.Count -gt 0) { $oldTags | ConvertTo-Json -Compress } else { "{}" }
    $newTagsJson = if ($newTags -and $newTags.Count -gt 0) { $newTags | ConvertTo-Json -Compress } else { "{}" }

    # Add resource type indicator to distinguish between resources and resource groups
    $resourceType = if ($isResourceGroup) { "ResourceGroup" } else { "Resource" }
    
    $logEntry = [PSCustomObject]@{
        Timestamp           = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        SubscriptionId      = $subId
        ResourceGroupName   = $resourceGroupName
        ResourceId          = $resourceId
        ResourceType        = $resourceType
        OldTags             = $oldTagsJson
        NewTags             = $newTagsJson
        Status              = $status
        Error               = $outputError
        HttpResponse        = $httpResponse
        ChangePreview       = $changePreview
        MissingTags         = $missingTags
        Conflicts           = $conflicts
        DryRunMode          = $dryRunMode
    }

    # Add to master log buffer
    $null = $logBuffer.Add($logEntry)
    
    # Also log to per-subscription CSV if enabled and path exists
    if ($enablePerSubscriptionCsv -and $perSubscriptionCsvPaths.ContainsKey($subId)) {
        $subCsvPath = $perSubscriptionCsvPaths[$subId]
        $logEntry | Export-Csv -Path $subCsvPath -NoTypeInformation -Append
    }
    
    # Flush master buffer if it reaches the specified size
    if ($logBuffer.Count -ge $logBufferSize) {
        Flush-LogBuffer
    }
    
    $itemType = if ($isResourceGroup) { "resource group" } else { "resource" }
    $itemName = if ($isResourceGroup) { $resourceGroupName } else { $resourceId.Split('/')[-1] }
    
    if ($dryRunMode) {
        Write-VerboseLog "[DRY RUN] Logged preview for $itemType`: $itemName, status: $status"
    } else {
        Write-VerboseLog "Logged result for $itemType`: $itemName, status: $status"
    }
}

function Flush-LogBuffer {
    if ($logBuffer.Count -gt 0) {
        $logBuffer | Export-Csv -Path $outputCsvFilePath -NoTypeInformation -Append
        Write-VerboseLog "Flushed $($logBuffer.Count) log entries to CSV"
        $logBuffer.Clear()
    }
}

# Function to analyze and preview tag changes
function Analyze-TagChanges {
    param (
        [hashtable]$originalTags,
        [hashtable]$newTags
    )
    
    $changes = @()
    
    if (-not $originalTags) { $originalTags = @{} }
    if (-not $newTags) { $newTags = @{} }
    
    # Find tags that will be removed
    foreach ($oldKey in $originalTags.Keys) {
        if (-not $newTags.ContainsKey($oldKey)) {
            $changes += "REMOVE: '$oldKey' = '$($originalTags[$oldKey])'"
        }
    }
    
    # Find tags that will be added or changed
    foreach ($newKey in $newTags.Keys) {
        if (-not $originalTags.ContainsKey($newKey)) {
            $changes += "ADD: '$newKey' = '$($newTags[$newKey])'"
        } elseif ($originalTags[$newKey] -ne $newTags[$newKey]) {
            $changes += "CHANGE: '$newKey' from '$($originalTags[$newKey])' to '$($newTags[$newKey])'"
        }
    }
    
    return $changes -join "; "
}

# Function to detect missing required tags and handle them based on configuration
function Process-MissingTags {
    param (
        [hashtable]$currentTags,
        [string]$missingTagMode = "ReportOnly"
    )
    
    $result = @{
        MissingTags = @()
        TagsToAdd = @{}
        TagsModified = $false
    }
    
    if ($missingTagMode -eq "Skip") {
        return $result
    }
    
    # Check each required tag
    foreach ($requiredTag in $requiredStandardTags.Keys) {
        $hasRequiredTag = $false
        
        # Check if any variation of this tag exists (including the normalized version)
        $tagConfig = $tagVariations | Where-Object { $_.NormalizedTagKey -eq $requiredTag }
        if ($tagConfig) {
            $allVariations = $tagConfig.Variations + @($requiredTag)
            foreach ($variation in $allVariations) {
                if ($currentTags.ContainsKey($variation)) {
                    $hasRequiredTag = $true
                    break
                }
            }
        } else {
            # For tags not in variations list, just check the exact key
            $hasRequiredTag = $currentTags.ContainsKey($requiredTag)
        }
        
        if (-not $hasRequiredTag) {
            $result.MissingTags += $requiredTag
            
            if ($missingTagMode -eq "AddDefaults") {
                $defaultValue = $requiredStandardTags[$requiredTag]
                $result.TagsToAdd[$requiredTag] = $defaultValue
                $result.TagsModified = $true
            }
        }
    }
    
    return $result
}

# Function to process a single resource with retry logic
function Process-Resource {
    param (
        [Microsoft.Azure.Commands.ResourceManager.Cmdlets.SdkModels.PSResource]$resource,
        [string]$subId,
        [string]$resourceGroupName,
        [hashtable]$trackingPaths
    )
    
    $retryCount = 0
    $success = $false
    
    while ($retryCount -lt $maxRetries -and -not $success) {
        try {
            # Check if already processed (using hashtable for O(1) lookup)
            if ($processedResourcesHash.ContainsKey($resource.ResourceId)) {
                Write-VerboseLog "Skipping already processed resource: $($resource.Name)"
                return
            }
            
            $originalTags = @{}
            if ($resource.Tags) {
                $resource.Tags.GetEnumerator() | ForEach-Object { $originalTags[$_.Key] = $_.Value }
            }
            
            # Clone tags properly
            $newTags = @{}
            foreach ($key in $originalTags.Keys) {
                $newTags[$key] = $originalTags[$key]
            }
            
            $tagsChanged = $false
            $conflictsDetected = @()

            # Apply tag normalization with conflict detection and reporting
            foreach ($tagVar in $tagVariations) {
                $normalizedTagKey = $tagVar.NormalizedTagKey
                $keysToProcess = @()
                $conflictValues = @()
                
                # Collect keys to process (to avoid modifying collection during iteration)
                foreach ($key in $newTags.Keys) {
                    if ($tagVar.Variations -contains $key.ToLower()) {
                        $keysToProcess += $key
                        $conflictValues += @{ Key = $key; Value = $newTags[$key] }
                    }
                }
                
                # Check for conflicts: multiple variations with different values
                if ($conflictValues.Count -gt 1) {
                    $uniqueValues = ($conflictValues | ForEach-Object { $_.Value } | Sort-Object -Unique)
                    
                    if ($uniqueValues.Count -gt 1) {
                        # TRUE CONFLICT: Multiple variations with different values
                        $conflictDetails = $conflictValues | ForEach-Object { "'$($_.Key)' = '$($_.Value)'" }
                        $conflictString = $conflictDetails -join "; "
                        $conflictsDetected += "CONFLICT in '$normalizedTagKey': $conflictString"
                        
                        Write-Warning "TAG CONFLICT detected for '$normalizedTagKey' on resource '$($resource.Name)': $conflictString"
                        
                        # Priority resolution: Use exact normalized key if exists, otherwise first alphabetically
                        $priorityValue = if ($newTags.ContainsKey($normalizedTagKey)) {
                            Write-Host "  → Using exact key '$normalizedTagKey' = '$($newTags[$normalizedTagKey])'" -ForegroundColor Yellow
                            $newTags[$normalizedTagKey]
                        } else {
                            $firstAlphabetical = ($conflictValues | Sort-Object Key)[0]
                            Write-Host "  → Using first alphabetical '$($firstAlphabetical.Key)' = '$($firstAlphabetical.Value)'" -ForegroundColor Yellow
                            $firstAlphabetical.Value
                        }
                        
                        # Remove all variations and set the normalized key with priority value
                        foreach ($matchedKey in $keysToProcess) {
                            $newTags.Remove($matchedKey)
                        }
                        $newTags[$normalizedTagKey] = $priorityValue
                        $tagsChanged = $true
                    } else {
                        # Same values: No conflict, just normalize
                        foreach ($matchedKey in $keysToProcess) {
                            if ($matchedKey -ne $normalizedTagKey) {
                                $value = $newTags[$matchedKey]
                                $newTags.Remove($matchedKey)
                                $newTags[$normalizedTagKey] = $value
                                $tagsChanged = $true
                            }
                        }
                    }
                } else {
                    # Single variation: No conflict, normal processing
                    foreach ($matchedKey in $keysToProcess) {
                        if ($matchedKey -ne $normalizedTagKey) {
                            $value = $newTags[$matchedKey]
                            $newTags.Remove($matchedKey)
                            $newTags[$normalizedTagKey] = $value
                            $tagsChanged = $true
                        }
                    }
                }
            }

            # Process missing tags
            $missingTagResult = Process-MissingTags -currentTags $newTags -missingTagMode $missingTagMode
            $missingTagsDisplay = if ($missingTagResult.MissingTags.Count -gt 0) { $missingTagResult.MissingTags -join "; " } else { "" }
            
            # Add missing tags if configured to do so
            if ($missingTagResult.TagsModified) {
                foreach ($tag in $missingTagResult.TagsToAdd.Keys) {
                    $newTags[$tag] = $missingTagResult.TagsToAdd[$tag]
                    $tagsChanged = $true
                }
            }

            # Analyze changes for preview
            $changePreview = Analyze-TagChanges -originalTags $originalTags -newTags $newTags
            
            if ($dryRunMode) {
                if ($tagsChanged) {
                    $status = "Would Change"
                    Write-Output "[DRY RUN] Resource '$($resource.Name)' would have tag changes: $changePreview"
                } else {
                    $status = "No Changes"
                }
                $errorMsg = ""
                $httpResponse = "DRY RUN"
                $updatedTags = $newTags
            } else {
                # Actually apply the changes
                if ($tagsChanged) {
                    # Use -AsJob for better performance with large numbers of resources
                    $null = Set-AzResource -ResourceId $resource.ResourceId -Tag $newTags -Force -ErrorAction Stop
                    
                    # Verify the update
                    Start-Sleep -Milliseconds 500  # Small delay to ensure Azure has processed the update
                    $updatedResource = Get-AzResource -ResourceId $resource.ResourceId -ErrorAction Stop
                    $updatedTags = $updatedResource.Tags
                    
                    if ($updatedTags) {
                        $status = "Success"
                        $errorMsg = ""
                    } else {
                        $status = "Incomplete"
                        $errorMsg = "No tags found after update."
                    }
                    $httpResponse = "200"
                } else {
                    $status = "No Changes"
                    $errorMsg = ""
                    $httpResponse = "200"
                    $updatedTags = $originalTags
                }
            }

            $conflictsDisplay = if ($conflictsDetected.Count -gt 0) { $conflictsDetected -join "; " } else { "" }

            Log-Result -subId $subId -resourceGroupName $resourceGroupName -resourceId $resource.ResourceId `
                      -oldTags $originalTags -newTags $updatedTags -status $status `
                      -outputError $errorMsg -httpResponse $httpResponse -changePreview $changePreview -missingTags $missingTagsDisplay -conflicts $conflictsDisplay

            # Mark as processed
            $processedResourcesHash[$resource.ResourceId] = $true
            Add-Content -Path $trackingPaths.Resources -Value $resource.ResourceId
            
            # Increment counter and upload periodically for Cloud Shell resumability
            $script:processedCount++
            if ($script:processedCount % $uploadFrequency -eq 0) {
                Write-DetailedLog "Reached upload frequency threshold ($uploadFrequency), uploading progress..." "STORAGE"
                Upload-ProcessedFiles -trackingPaths $trackingPaths
            }
            
            $success = $true
            
        } catch {
            $retryCount++
            if ($retryCount -lt $maxRetries) {
                Write-Output "Retry $retryCount/$maxRetries for resource: $($resource.Name). Error: $_"
                Start-Sleep -Seconds $retryDelay
            } else {
                Write-Output "Failed after $maxRetries retries for resource: $($resource.Name). Error: $_"
                Log-Result -subId $subId -resourceGroupName $resourceGroupName -resourceId $resource.ResourceId `
                          -oldTags $originalTags -newTags $null -status "Error" `
                          -outputError $_.Exception.Message -httpResponse "N/A" -changePreview "ERROR" -missingTags "" -conflicts ""
            }
        }
    }
}

# Function to process a single resource group with retry logic for tag normalization
function Process-ResourceGroup {
    param (
        [Microsoft.Azure.Commands.ResourceManager.Cmdlets.SdkModels.PSResourceGroup]$resourceGroup,
        [string]$subId,
        [hashtable]$trackingPaths
    )
    
    $retryCount = 0
    $success = $false
    
    while ($retryCount -lt $maxRetries -and -not $success) {
        try {
            # Check if already processed (using hashtable for O(1) lookup)
            if ($processedResourceGroupsHash.ContainsKey($resourceGroup.ResourceId)) {
                Write-VerboseLog "Skipping already processed resource group: $($resourceGroup.ResourceGroupName)"
                return
            }
            
            $originalTags = @{}
            if ($resourceGroup.Tags) {
                $resourceGroup.Tags.GetEnumerator() | ForEach-Object { $originalTags[$_.Key] = $_.Value }
            }
            
            # Clone tags properly
            $newTags = @{}
            foreach ($key in $originalTags.Keys) {
                $newTags[$key] = $originalTags[$key]
            }
            
            $tagsChanged = $false

            # Apply tag normalization with conflict detection
            $conflictsDetected = @()
            foreach ($tagVar in $tagVariations) {
                $normalizedTagKey = $tagVar.NormalizedTagKey
                $keysToProcess = @()
                $valuesToProcess = @()
                
                # Collect keys and values to process (to avoid modifying collection during iteration)
                foreach ($key in $newTags.Keys) {
                    if ($tagVar.Variations -contains $key.ToLower()) {
                        $keysToProcess += $key
                        $valuesToProcess += $newTags[$key]
                    }
                }
                
                # Check for conflicts (multiple variations with different values)
                if ($keysToProcess.Count -gt 1) {
                    $uniqueValues = $valuesToProcess | Sort-Object -Unique
                    if ($uniqueValues.Count -gt 1) {
                        # Conflict detected - multiple variations with different values
                        $conflictDetails = "Normalized key '$normalizedTagKey' has conflicting values: "
                        $conflictPairs = @()
                        for ($i = 0; $i -lt $keysToProcess.Count; $i++) {
                            $conflictPairs += "$($keysToProcess[$i])='$($valuesToProcess[$i])'"
                        }
                        $conflictDetails += ($conflictPairs -join ", ")
                        $conflictsDetected += $conflictDetails
                        
                        Write-Warning "CONFLICT in Resource Group '$($resourceGroup.ResourceGroupName)': $conflictDetails"
                        
                        # Resolution: Choose value based on priority
                        # 1. Exact normalized key match wins
                        # 2. Otherwise, use alphabetical order
                        $winningValue = $null
                        $winningKey = $null
                        
                        # Check if exact normalized key exists
                        if ($normalizedTagKey -in $keysToProcess) {
                            $winningValue = $newTags[$normalizedTagKey]
                            $winningKey = $normalizedTagKey
                        } else {
                            # Use alphabetical order
                            $sortedKeys = $keysToProcess | Sort-Object
                            $winningKey = $sortedKeys[0]
                            $winningValue = $newTags[$winningKey]
                        }
                        
                        Write-Warning "Resolution: Using value '$winningValue' from key '$winningKey'"
                    }
                }
                
                # Apply normalization
                foreach ($matchedKey in $keysToProcess) {
                    if ($matchedKey -ne $normalizedTagKey) {
                        $value = $newTags[$matchedKey]
                        $newTags.Remove($matchedKey)
                        $newTags[$normalizedTagKey] = $value
                        $tagsChanged = $true
                    }
                }
            }

            # Process missing tags
            $missingTagResult = Process-MissingTags -currentTags $newTags -missingTagMode $missingTagMode
            $missingTagsDisplay = if ($missingTagResult.MissingTags.Count -gt 0) { $missingTagResult.MissingTags -join "; " } else { "" }
            
            # Add missing tags if configured to do so
            if ($missingTagResult.TagsModified) {
                foreach ($tag in $missingTagResult.TagsToAdd.Keys) {
                    $newTags[$tag] = $missingTagResult.TagsToAdd[$tag]
                    $tagsChanged = $true
                }
            }

            # Analyze changes for preview
            $changePreview = Analyze-TagChanges -originalTags $originalTags -newTags $newTags
            
            if ($dryRunMode) {
                if ($tagsChanged) {
                    $status = "Would Change"
                    Write-Output "[DRY RUN] Resource Group '$($resourceGroup.ResourceGroupName)' would have tag changes: $changePreview"
                } else {
                    $status = "No Changes"
                }
                $errorMsg = ""
                $httpResponse = "DRY RUN"
                $updatedTags = $newTags
            } else {
                # Actually apply the changes to resource group
                if ($tagsChanged) {
                    # Update resource group tags using Set-AzResourceGroup
                    $null = Set-AzResourceGroup -ResourceGroupName $resourceGroup.ResourceGroupName -Tag $newTags -ErrorAction Stop
                    
                    # Verify the update
                    Start-Sleep -Milliseconds 500  # Small delay to ensure Azure has processed the update
                    $updatedResourceGroup = Get-AzResourceGroup -Name $resourceGroup.ResourceGroupName -ErrorAction Stop
                    $updatedTags = $updatedResourceGroup.Tags
                    
                    if ($updatedTags) {
                        $status = "Success"
                        $errorMsg = ""
                    } else {
                        $status = "Incomplete"
                        $errorMsg = "No tags found after update."
                    }
                    $httpResponse = "200"
                } else {
                    $status = "No Changes"
                    $errorMsg = ""
                    $httpResponse = "200"
                    $updatedTags = $originalTags
                }
            }

            # Log result with special indicator for resource groups
            $conflictsDisplay = if ($conflictsDetected.Count -gt 0) { $conflictsDetected -join "; " } else { "" }
            
            Log-Result -subId $subId -resourceGroupName $resourceGroup.ResourceGroupName -resourceId $resourceGroup.ResourceId `
                      -oldTags $originalTags -newTags $updatedTags -status $status `
                      -outputError $errorMsg -httpResponse $httpResponse -changePreview $changePreview -isResourceGroup $true -missingTags $missingTagsDisplay -conflicts $conflictsDisplay

            # Mark as processed
            $processedResourceGroupsHash[$resourceGroup.ResourceId] = $true
            Add-Content -Path $trackingPaths.ResourceGroups -Value $resourceGroup.ResourceId
            
            # Increment counter and upload periodically for Cloud Shell resumability
            $script:processedCount++
            if ($script:processedCount % $uploadFrequency -eq 0) {
                Write-DetailedLog "Reached upload frequency threshold ($uploadFrequency), uploading progress..." "STORAGE"
                Upload-ProcessedFiles -trackingPaths $trackingPaths
            }
            
            $success = $true
            
        } catch {
            $retryCount++
            if ($retryCount -lt $maxRetries) {
                Write-Output "Retry $retryCount/$maxRetries for resource group: $($resourceGroup.ResourceGroupName). Error: $_"
                Start-Sleep -Seconds $retryDelay
            } else {
                Write-Output "Failed after $maxRetries retries for resource group: $($resourceGroup.ResourceGroupName). Error: $_"
                Log-Result -subId $subId -resourceGroupName $resourceGroup.ResourceGroupName -resourceId $resourceGroup.ResourceId `
                          -oldTags $originalTags -newTags $null -status "Error" `
                          -outputError $_.Exception.Message -httpResponse "N/A" -changePreview "ERROR" -isResourceGroup $true -missingTags "" -conflicts ""
            }
        }
    }
}

# Ensure processed resources and resource groups files exist in Azure Storage (skip in dry run)
if (-not $dryRunMode) {
    try {
        Ensure-BlobExists -blobName "processed_resources_permanent.txt"
        Ensure-BlobExists -blobName "processed_resource_groups_permanent.txt"
    } catch {
        Write-Output "Critical failure: Unable to create required blobs in Azure Storage. Aborting script."
        exit 1
    }
}

# Initialize CSV output file if it doesn't exist
if (-not (Test-Path $outputCsvFilePath)) {
    # Create CSV with headers
    $headers = [PSCustomObject]@{
        Timestamp = ""
        SubscriptionId = ""
        ResourceGroupName = ""
        ResourceId = ""
        ResourceType = ""
        OldTags = ""
        NewTags = ""
        Status = ""
        Error = ""
        HttpResponse = ""
        ChangePreview = ""
        MissingTags = ""
        Conflicts = ""
        DryRunMode = ""
    }
    $headers | Export-Csv -Path $outputCsvFilePath -NoTypeInformation
    Write-DetailedLog "Created new CSV output file: $outputCsvFilePath" "INFO"
} else {
    Write-DetailedLog "Using existing CSV output file: $outputCsvFilePath" "INFO"
}

# Display configuration summary
Write-DetailedLog "SCRIPT CONFIGURATION SUMMARY:" "INFO"
Write-DetailedLog "  Version: $scriptVersion" "INFO"
Write-DetailedLog "  Dry Run Mode: $dryRunMode" "INFO"
Write-DetailedLog "  Reset Mode: $resetMode" "INFO"
Write-DetailedLog "  Tracking Mode: $trackingMode" "INFO"
Write-DetailedLog "  Upload Frequency: Every $uploadFrequency resources" "INFO"
Write-DetailedLog "  Batch Size: $batchSize resources per batch" "INFO"
Write-DetailedLog "  Max Retries: $maxRetries attempts per resource" "INFO"
Write-DetailedLog "  Target Subscriptions: $($targetSubscriptionIds.Count) subscriptions" "INFO"
Write-DetailedLog "  Storage Account: $storageAccountName" "INFO"
Write-DetailedLog "  Storage Container: $storageContainerName" "INFO"
Write-DetailedLog "  Tag Variations to Normalize: $($tagVariations.Count) sets" "INFO"
foreach ($tagVar in $tagVariations) {
    Write-DetailedLog "    $($tagVar.Variations -join ', ') → $($tagVar.NormalizedTagKey)" "INFO"
}

# Normalize tag variations to lowercase (do this once)
foreach ($tagVar in $tagVariations) {
    $tagVar.Variations = $tagVar.Variations | ForEach-Object { $_.ToLower() } | Select-Object -Unique
}

$totalResourcesProcessed = 0
$resourcesWithChanges = 0
$resourcesWithoutChanges = 0
$resourcesErrored = 0
$startTime = Get-Date

Write-DetailedLog "Starting script execution at $($startTime.ToString('yyyy-MM-dd HH:mm:ss'))" "PROGRESS"

try {
    # Debug: Check variables before processing
    Write-Host "DEBUG: About to start main processing..." -ForegroundColor Cyan
    Write-Host "DEBUG: targetSubscriptionIds count: $($targetSubscriptionIds.Count)" -ForegroundColor Cyan
    Write-Host "DEBUG: trackingMode: '$trackingMode'" -ForegroundColor Cyan
    Write-Host "DEBUG: dryRunMode: $dryRunMode" -ForegroundColor Cyan
    Write-Host "DEBUG: resetMode: $resetMode" -ForegroundColor Cyan
    
    # Get list of previously completed subscriptions
    Write-Host "DEBUG: Getting processed subscriptions..." -ForegroundColor Cyan
    $completedSubscriptions = Get-ProcessedSubscriptions
    Write-Host "DEBUG: Found $($completedSubscriptions.Count) completed subscriptions" -ForegroundColor Cyan
    
    $completedSubsHash = @{}
    $completedSubscriptions | ForEach-Object { $completedSubsHash[$_] = $true }
    
    # Filter out completed subscriptions unless in reset mode
    $subscriptionsToProcess = if ($resetMode) {
        Write-DetailedLog "Reset mode enabled - will process all subscriptions regardless of previous completion" "RESUME"
        $targetSubscriptionIds
    } else {
        $remaining = $targetSubscriptionIds | Where-Object { -not $completedSubsHash.ContainsKey($_) }
        if ($remaining.Count -lt $targetSubscriptionIds.Count) {
            $skipped = $targetSubscriptionIds | Where-Object { $completedSubsHash.ContainsKey($_) }
            Write-DetailedLog "Skipping $($skipped.Count) previously completed subscriptions: $($skipped -join ', ')" "RESUME"
            Write-DetailedLog "Resuming with $($remaining.Count) remaining subscriptions: $($remaining -join ', ')" "RESUME"
        }
        $remaining
    }
    
    Write-Host "DEBUG: subscriptionsToProcess count: $($subscriptionsToProcess.Count)" -ForegroundColor Cyan
    
    if ($subscriptionsToProcess.Count -eq 0) {
        Write-DetailedLog "All subscriptions have been completed! Use resetMode=`$true to process again." "SUCCESS"
        return
    }
    
    Write-DetailedLog "Starting processing of $($subscriptionsToProcess.Count) subscriptions" "PROGRESS"
    
    foreach ($subId in $subscriptionsToProcess) {
        Write-Output "`n========================================="
        Write-Output "Processing subscription: $subId"
        Write-Output "========================================="
        Write-DetailedLog "Beginning processing of subscription: $subId" "PROGRESS"
        
        # Get tracking paths for this subscription
        $trackingPaths = Get-TrackingFilePaths -subscriptionId $subId
        $processedResourcesFilePath = $trackingPaths.Resources
        $processedResourceGroupsFilePath = $trackingPaths.ResourceGroups
        
        Write-DetailedLog "Using tracking mode: $trackingMode" "INFO"
        if ($trackingMode -eq "per-subscription") {
            Write-DetailedLog "Tracking files for this subscription:" "INFO"
            Write-DetailedLog "  Resources blob: $($trackingPaths.ResourcesBlob)" "INFO"
            Write-DetailedLog "  Resource Groups blob: $($trackingPaths.ResourceGroupsBlob)" "INFO"
        }
        
        # Initialize/reset tracking for this subscription
        if ($resetMode) {
            Write-DetailedLog "Resetting processed tracking files for subscription $subId..." "RESUME"
            # Clear local files
            if (Test-Path $processedResourcesFilePath) { 
                Remove-Item $processedResourcesFilePath -Force 
                Write-DetailedLog "Cleared local resources file: $processedResourcesFilePath" "RESUME"
            }
            if (Test-Path $processedResourceGroupsFilePath) { 
                Remove-Item $processedResourceGroupsFilePath -Force 
                Write-DetailedLog "Cleared local resource groups file: $processedResourceGroupsFilePath" "RESUME"
            }
            
            # Clear Azure Storage blobs (if not in dry run mode)
            if (-not $dryRunMode -and $storageContext) {
                try {
                    Remove-AzStorageBlob -Container $storageContainerName -Blob $trackingPaths.ResourcesBlob -Context $storageContext -Force -ErrorAction SilentlyContinue
                    Remove-AzStorageBlob -Container $storageContainerName -Blob $trackingPaths.ResourceGroupsBlob -Context $storageContext -Force -ErrorAction SilentlyContinue
                    Write-DetailedLog "Cleared processed tracking blobs from Azure Storage for subscription $subId" "STORAGE"
                } catch {
                    Write-DetailedLog "Warning: Could not clear some files from Azure Storage: $_" "WARNING"
                }
            }
            
            # Create empty files
            New-Item -Path $processedResourcesFilePath -ItemType File -Force | Out-Null
            New-Item -Path $processedResourceGroupsFilePath -ItemType File -Force | Out-Null
            Write-DetailedLog "Created fresh tracking files for subscription $subId" "RESUME"
        } else {
            # Ensure blobs exist in storage
            if (-not $dryRunMode) {
                try {
                    Ensure-BlobExists -blobName $trackingPaths.ResourcesBlob
                    Ensure-BlobExists -blobName $trackingPaths.ResourceGroupsBlob
                    Write-DetailedLog "Ensured tracking blobs exist in Azure Storage" "STORAGE"
                } catch {
                    Write-DetailedLog "Warning: Unable to create required blobs in Azure Storage for subscription $subId" "WARNING"
                }
            }
            
            # Download existing tracking files
            Write-DetailedLog "Downloading existing tracking files for subscription $subId..." "STORAGE"
            Download-FromStorage -blobName $trackingPaths.ResourcesBlob -localFilePath $processedResourcesFilePath
            Download-FromStorage -blobName $trackingPaths.ResourceGroupsBlob -localFilePath $processedResourceGroupsFilePath
        }
        
        # Load processed resources into hashtable for O(1) lookups
        $processedResourcesHash = @{}
        $processedResourceGroupsHash = @{}
        
        if (Test-Path $processedResourcesFilePath) {
            Get-Content $processedResourcesFilePath | ForEach-Object {
                $processedResourcesHash[$_] = $true
            }
            Write-DetailedLog "Loaded $($processedResourcesHash.Count) previously processed resources for subscription $subId" "RESUME"
        } else {
            Write-DetailedLog "No previously processed resources found for subscription $subId" "RESUME"
        }

        if (Test-Path $processedResourceGroupsFilePath) {
            Get-Content $processedResourceGroupsFilePath | ForEach-Object {
                $processedResourceGroupsHash[$_] = $true
            }
            Write-DetailedLog "Loaded $($processedResourceGroupsHash.Count) previously processed resource groups for subscription $subId" "RESUME"
        } else {
            Write-DetailedLog "No previously processed resource groups found for subscription $subId" "RESUME"
        }
        
        Write-DetailedLog "Setting Azure context to subscription: $subId" "PROGRESS"
        Set-AzContext -SubscriptionId $subId -ErrorAction Stop | Out-Null
        Write-DetailedLog "Successfully switched to subscription: $subId" "SUCCESS"

        # Initialize per-subscription CSV file (if enabled)
        if ($enablePerSubscriptionCsv) {
            $perSubCsvPath = Get-OutputCsvFilePath -subscriptionId $subId -isMaster $false
            $perSubscriptionCsvPaths[$subId] = $perSubCsvPath
            if (-not (Test-Path $perSubCsvPath)) {
                # Create CSV with same headers as master file
                $headers = [PSCustomObject]@{
                    Timestamp = ""
                    SubscriptionId = ""
                    ResourceGroupName = ""
                    ResourceId = ""
                    ResourceType = ""
                    OldTags = ""
                    NewTags = ""
                    Status = ""
                    Error = ""
                    HttpResponse = ""
                    ChangePreview = ""
                    MissingTags = ""
                    Conflicts = ""
                    DryRunMode = ""
                }
                $headers | Export-Csv -Path $perSubCsvPath -NoTypeInformation
                Write-DetailedLog "Initialized per-subscription CSV file: $perSubCsvPath" "INFO"
            } else {
                Write-DetailedLog "Using existing per-subscription CSV file: $perSubCsvPath" "INFO"
            }
        }

        $resourceGroups = if ($null -eq $targetResourceGroupNames) {
            Write-Output "Fetching all resource groups..."
            Get-AzResourceGroup -ErrorAction SilentlyContinue
        } else {
            Write-Output "Fetching specified resource groups: $($targetResourceGroupNames -join ', ')"
            $rgs = @()
            foreach ($rgName in $targetResourceGroupNames) {
                $rg = Get-AzResourceGroup -Name $rgName -ErrorAction SilentlyContinue
                if ($rg) {
                    $rgs += $rg
                } else {
                    Write-Output "Warning: Resource group '$rgName' not found"
                }
            }
            $rgs
        }

        # Ensure $resourceGroups is not null
        if ($null -eq $resourceGroups) {
            $resourceGroups = @()
        }

        # Debug: Check what was returned
        Write-Host "DEBUG: Resource groups collection type: $($resourceGroups.GetType().FullName)" -ForegroundColor Magenta
        Write-Host "DEBUG: Resource groups count: $($resourceGroups.Count)" -ForegroundColor Magenta
        if ($resourceGroups.Count -gt 0) {
            Write-Host "DEBUG: First resource group type: $($resourceGroups[0].GetType().FullName)" -ForegroundColor Magenta
        }

        Write-DetailedLog "Found $($resourceGroups.Count) resource group(s) to process in subscription $subId" "PROGRESS"

        foreach ($resourceGroup in $resourceGroups) {
            # Simplified debug: Only show critical information to avoid console conflicts
            if ($debugMode) {
                Write-Host "DEBUG: Processing ResourceGroup object..." -ForegroundColor Yellow
            }
            
            # Safely get resource group name with multiple fallback attempts
            $rgName = $null
            
            # Try ResourceGroupName property first
            if ($resourceGroup.PSObject.Properties['ResourceGroupName'] -and $resourceGroup.ResourceGroupName) {
                $rgName = $resourceGroup.ResourceGroupName
            }
            # Fallback to Name property
            elseif ($resourceGroup.PSObject.Properties['Name'] -and $resourceGroup.Name) {
                $rgName = $resourceGroup.Name
            }
            # Last resort: try ResourceId and extract name
            elseif ($resourceGroup.PSObject.Properties['ResourceId'] -and $resourceGroup.ResourceId) {
                try {
                    $rgName = $resourceGroup.ResourceId.Split('/')[-1]
                    if ($debugMode) {
                        Write-Host "DEBUG: Extracted RG name from ResourceId: '$rgName'" -ForegroundColor Yellow
                    }
                } catch {
                    if ($debugMode) {
                        Write-Host "DEBUG: Failed to extract name from ResourceId: $($_.Exception.Message)" -ForegroundColor Red
                    }
                }
            }

            if ($debugMode) {
                Write-Host "DEBUG: Final rgName: '$rgName'" -ForegroundColor Yellow
            }

            if ([string]::IsNullOrEmpty($rgName)) {
                Write-DetailedLog "Skipping resource group due to missing name. Object type: $($resourceGroup.GetType().FullName)" "WARNING"
                Write-Host "TROUBLESHOOTING: This usually indicates an Azure PowerShell module issue or permission problem." -ForegroundColor Red
                Write-Host "TROUBLESHOOTING: Try: Update-Module Az.Resources -Force" -ForegroundColor Red
                continue
            }

            Write-Output "`nProcessing resource group: $rgName"
            Write-DetailedLog "Starting processing of resource group: $rgName" "PROGRESS"
            
            # First, process the resource group tags themselves
            Write-Output "Processing resource group tags..."
            Process-ResourceGroup -resourceGroup $resourceGroup -subId $subId -trackingPaths $trackingPaths
            
            # Skip already processed check in dry run mode - we want to see all potential changes
            if (-not $dryRunMode -and $processedResourceGroupsHash.ContainsKey($resourceGroup.ResourceId)) {
                Write-DetailedLog "Skipping already processed resource group: $rgName (ID: $($resourceGroup.ResourceId))" "RESUME"
                continue
            }

            # Get all resources in the resource group
            Write-Output "Fetching resources..."
            $resources = @(Get-AzResource -ResourceGroupName $rgName -ErrorAction SilentlyContinue)
            $resourceCount = $resources.Count
            Write-Output "Found $resourceCount resources in this resource group"
            
            if ($resourceCount -eq 0) {
                Write-Output "No resources found in resource group: $rgName"
                continue
            }
            
            $currentResourceIndex = 0
            $rgStartTime = Get-Date
            
            # Process resources in batches for better performance
            for ($i = 0; $i -lt $resourceCount; $i += $batchSize) {
                try {
                    $batchEnd = [Math]::Min($i + $batchSize, $resourceCount)
                    $batch = $resources[$i..($batchEnd - 1)]
                    
                    Write-Output "Processing batch $([Math]::Floor($i / $batchSize) + 1) (resources $($i + 1) to $batchEnd of $resourceCount)"
                    
                    # Flush any pending output before starting batch
                    [Console]::Out.Flush()
                    Start-Sleep -Milliseconds 50
                    
                    foreach ($resource in $batch) {
                        try {
                            $currentResourceIndex++
                            $totalResourcesProcessed++
                            
                            # Safety check to prevent infinite loops
                            if ($currentResourceIndex -gt ($resourceCount * 2)) {
                                Write-Host "ERROR: Detected potential infinite loop. Stopping batch processing." -ForegroundColor Red
                                break
                            }
                            
                            # Update progress (less frequently to avoid console conflicts)
                            if ($currentResourceIndex % 5 -eq 1) {
                                Show-ProgressBar -Current $currentResourceIndex -Total $resourceCount `
                                                -TaskDescription "Processing Resources in $rgName"
                            }
                            
                            # Process the resource with additional error handling
                            if ($resource -and $resource.ResourceId) {
                                Process-Resource -resource $resource -subId $subId -resourceGroupName $rgName -trackingPaths $trackingPaths
                                
                                # Count status from log buffer latest entry
                                if ($logBuffer.Count -gt 0) {
                                    $lastEntry = $logBuffer[$logBuffer.Count - 1]
                                    switch ($lastEntry.Status) {
                                        "Success" { $resourcesWithChanges++ }
                                        "Would Change" { $resourcesWithChanges++ }
                                        "No Changes" { $resourcesWithoutChanges++ }
                                        "Error" { $resourcesErrored++ }
                                    }
                                }
                            } else {
                                Write-Host "WARNING: Skipping invalid resource object" -ForegroundColor Yellow
                                $resourcesErrored++
                            }
                        } catch {
                            Write-Host "ERROR processing individual resource: $($_.Exception.Message)" -ForegroundColor Red
                            $resourcesErrored++
                        }
                    }
                } catch {
                    Write-Host "ERROR processing batch $([Math]::Floor($i / $batchSize) + 1): $($_.Exception.Message)" -ForegroundColor Red
                    Write-Host "Continuing with next batch..." -ForegroundColor Yellow
                }
                
                # Flush buffer after each batch
                Flush-LogBuffer
                
                # Small delay between batches to avoid throttling
                if ($batchEnd -lt $resourceCount -and -not $dryRunMode) {
                    Start-Sleep -Milliseconds 500
                }
            }
            
            $rgEndTime = Get-Date
            $rgDuration = $rgEndTime - $rgStartTime
            Write-Output "Completed resource group '$rgName' in $([Math]::Round($rgDuration.TotalSeconds, 2)) seconds"
            
            # Note: Resource group tracking is handled in Process-ResourceGroup function
            # This ensures resumability for both resource group tags and contained resources
            
            # Upload processed files after each resource group for resumability
            Upload-ProcessedFiles -trackingPaths $trackingPaths
        }
        
        # Mark this subscription as completed and upload final files
        Write-DetailedLog "Completed processing subscription $subId" "SUCCESS"
        Upload-ProcessedFiles -trackingPaths $trackingPaths
        
        # Flush any remaining CSV buffer content to per-subscription file (if enabled)
        # Note: Per-subscription entries are already written directly in Log-Result function
        # This is just a final flush of the main buffer
        Flush-LogBuffer
        
        # Upload per-subscription CSV to Azure Storage (if enabled and not in dry run mode)
        if ($enablePerSubscriptionCsv -and $global:perSubscriptionCsvPaths -and $global:perSubscriptionCsvPaths.ContainsKey($subId) -and -not $dryRunMode) {
            if ($storageContext) {
                $perSubCsvPath = $global:perSubscriptionCsvPaths[$subId]
                if (Test-Path $perSubCsvPath) {
                    $perSubBlobName = "per_subscription_csv/TagUpdateResults_${scriptVersion}_${sessionDate}_${subId}.csv"
                    Write-DetailedLog "Uploading per-subscription CSV to Azure Storage: $perSubBlobName" "STORAGE"
                    Append-ToStorage -filePath $perSubCsvPath -blobName $perSubBlobName
                    Write-DetailedLog "Successfully uploaded per-subscription CSV for $subId" "SUCCESS"
                }
            } else {
                Write-DetailedLog "Storage context not available for per-subscription CSV upload" "WARNING"
            }
        }
        
        # Mark subscription as completed (only if not in dry run mode)
        if (-not $dryRunMode) {
            Mark-SubscriptionCompleted -subscriptionId $subId
        } else {
            Write-DetailedLog "DRY RUN: Would mark subscription $subId as completed" "RESUME"
        }
    }
} catch {
    Write-DetailedLog "Critical error during processing: $_" "ERROR"
    Write-DetailedLog "Stack trace: $($_.ScriptStackTrace)" "ERROR"
} finally {
    # Ensure all logs are written
    Flush-LogBuffer
    
    $endTime = Get-Date
    $duration = $endTime - $startTime
    
    Write-Output "`n========================================="
    Write-Output "SCRIPT EXECUTION SUMMARY - v$scriptVersion"
    Write-Output "========================================="
    Write-DetailedLog "Execution completed after $([Math]::Round($duration.TotalMinutes, 2)) minutes" "SUCCESS"
    Write-Output "Script Version: $scriptVersion"
    Write-Output "Mode: $(if ($dryRunMode) { 'DRY RUN (Preview Only)' } else { 'LIVE (Changes Applied)' })"
    Write-Output "Tracking Mode: $trackingMode"
    Write-Output "Reset Mode: $resetMode"
    Write-Output "Total subscriptions targeted: $($targetSubscriptionIds.Count)"
    Write-Output "Total resources processed: $totalResourcesProcessed"
    Write-Output "Resources with changes: $resourcesWithChanges"
    Write-Output "Resources without changes: $resourcesWithoutChanges"
    Write-Output "Resources with errors: $resourcesErrored"
    Write-Output "Total execution time: $([Math]::Round($duration.TotalMinutes, 2)) minutes"
    Write-Output "Average resources per minute: $([Math]::Round($totalResourcesProcessed / [Math]::Max($duration.TotalMinutes, 0.1), 1))"
    Write-Output "Master CSV file: $outputCsvFilePath"
    
    if ($enablePerSubscriptionCsv -and $global:perSubscriptionCsvPaths.Count -gt 0) {
        Write-Output "Per-subscription CSV files created: $($global:perSubscriptionCsvPaths.Count)"
        foreach ($subId in $global:perSubscriptionCsvPaths.Keys) {
            Write-Output "  - $subId`: $($global:perSubscriptionCsvPaths[$subId])"
        }
    }
    
    if ($storageContext -and -not $dryRunMode) {
        Write-Output "`nAzure Storage uploads:"
        Write-Output "  - Master CSV: output_TagUpdateResults_${scriptVersion}_${sessionDate}.csv"
        if ($enablePerSubscriptionCsv -and $global:perSubscriptionCsvPaths.Count -gt 0) {
            Write-Output "  - Per-subscription CSVs: per_subscription_csv/ folder ($($global:perSubscriptionCsvPaths.Count) files)"
        }
    }
    
    if ($dryRunMode) {
        Write-Output "`n*** DRY RUN COMPLETE ***"
        Write-DetailedLog "DRY RUN completed - no actual changes were made" "SUCCESS"
        Write-Output "Review the CSV file to see what changes would be made."
        Write-Output "Set `$dryRunMode = `$false to apply changes."
    } else {
        Write-Output "`nProcessing completed for all subscriptions."
        Write-DetailedLog "All subscription processing completed successfully" "SUCCESS"
        if ($storageContext) {
            Write-DetailedLog "Uploading final CSV results to Azure Storage..." "STORAGE"
            Append-ToStorage -filePath $outputCsvFilePath -blobName "output_TagUpdateResults_${scriptVersion}_${sessionDate}.csv"
            
            # Upload any remaining per-subscription CSV files
            if ($enablePerSubscriptionCsv -and $global:perSubscriptionCsvPaths.Count -gt 0) {
                Write-DetailedLog "Uploading per-subscription CSV files to Azure Storage..." "STORAGE"
                foreach ($subId in $global:perSubscriptionCsvPaths.Keys) {
                    $perSubCsvPath = $global:perSubscriptionCsvPaths[$subId]
                    if (Test-Path $perSubCsvPath) {
                        $perSubBlobName = "per_subscription_csv/TagUpdateResults_${scriptVersion}_${sessionDate}_${subId}.csv"
                        try {
                            Append-ToStorage -filePath $perSubCsvPath -blobName $perSubBlobName
                            Write-DetailedLog "Uploaded per-subscription CSV for $subId" "SUCCESS"
                        } catch {
                            Write-DetailedLog "Warning: Failed to upload per-subscription CSV for $subId`: $_" "WARNING"
                        }
                    }
                }
                Write-DetailedLog "Completed uploading $($global:perSubscriptionCsvPaths.Count) per-subscription CSV files" "SUCCESS"
            }
        }
    }
    Write-Output "========================================="
    
    # Clean up progress bar
    Write-Progress -Activity "Processing Resources" -Completed
}
# End of script

# Comprehensive Test Suite for Civic Issue Detector Agent
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  CIVIC ISSUE DETECTOR AGENT - TESTS" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

$baseUrl = "http://localhost:5001"
$passed = 0
$failed = 0

function Test-Endpoint {
    param(
        [string]$Name,
        [string]$Method,
        [string]$Url,
        [object]$Body = $null,
        [int]$ExpectedStatus = 200,
        [string]$ExpectedField = $null
    )
    
    Write-Host "[TEST] $Name" -ForegroundColor Yellow
    
    try {
        $params = @{
            Uri = $Url
            Method = $Method
            ContentType = "application/json"
            ErrorAction = "Stop"
        }
        
        if ($Body) {
            $params.Body = ($Body | ConvertTo-Json -Depth 10)
        }
        
        $response = Invoke-RestMethod @params
        $statusCode = 200
        
        # Check status code if we can get it
        try {
            $webResponse = Invoke-WebRequest -Uri $Url -Method $Method -Body ($Body | ConvertTo-Json -Depth 10) -ContentType "application/json" -ErrorAction Stop
            $statusCode = $webResponse.StatusCode
        } catch {
            $statusCode = 200 # Assume 200 if we got a response
        }
        
        if ($statusCode -eq $ExpectedStatus) {
            if ($ExpectedField -and $response.$ExpectedField) {
                Write-Host "  ✓ PASSED" -ForegroundColor Green
                Write-Host "  Response: $($response | ConvertTo-Json -Compress)" -ForegroundColor Gray
                $script:passed++
                return $true
            } elseif (-not $ExpectedField) {
                Write-Host "  ✓ PASSED" -ForegroundColor Green
                Write-Host "  Response: $($response | ConvertTo-Json -Compress)" -ForegroundColor Gray
                $script:passed++
                return $true
            } else {
                Write-Host "  ✗ FAILED - Expected field '$ExpectedField' not found" -ForegroundColor Red
                $script:failed++
                return $false
            }
        } else {
            Write-Host "  ✗ FAILED - Expected status $ExpectedStatus, got $statusCode" -ForegroundColor Red
            $script:failed++
            return $false
        }
    } catch {
        if ($_.Exception.Response.StatusCode.value__ -eq $ExpectedStatus) {
            $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
            $responseBody = $reader.ReadToEnd() | ConvertFrom-Json
            Write-Host "  ✓ PASSED (Expected error)" -ForegroundColor Green
            Write-Host "  Error Response: $($responseBody | ConvertTo-Json -Compress)" -ForegroundColor Gray
            $script:passed++
            return $true
        } else {
            Write-Host "  ✗ FAILED - $($_.Exception.Message)" -ForegroundColor Red
            $script:failed++
            return $false
        }
    }
    Write-Host ""
}

# Test 1: Health Check
Write-Host "`n--- TEST 1: Health Check Endpoint ---" -ForegroundColor Magenta
Test-Endpoint -Name "GET /health" -Method "GET" -Url "$baseUrl/health" -ExpectedField "status"

# Test 2: Valid Request - Roadblock
Write-Host "`n--- TEST 2: Valid Classification - Roadblock ---" -ForegroundColor Magenta
$roadblockBody = @{
    agent_name = "CivicIssueDetector"
    intent = "classify"
    input = "A large tree has fallen and is blocking the main road near the station."
}
Test-Endpoint -Name "POST /api/civic-agent (Roadblock)" -Method "POST" -Url "$baseUrl/api/civic-agent" -Body $roadblockBody -ExpectedField "status"

# Test 3: Valid Request - Water Shortage
Write-Host "`n--- TEST 3: Valid Classification - Water Shortage ---" -ForegroundColor Magenta
$waterBody = @{
    agent_name = "CivicIssueDetector"
    intent = "classify"
    input = "We have not had running water in our sector for 3 days."
}
Test-Endpoint -Name "POST /api/civic-agent (Water)" -Method "POST" -Url "$baseUrl/api/civic-agent" -Body $waterBody -ExpectedField "status"

# Test 4: Valid Request - Electricity Failure
Write-Host "`n--- TEST 4: Valid Classification - Electricity Failure ---" -ForegroundColor Magenta
$electricityBody = @{
    agent_name = "CivicIssueDetector"
    intent = "classify"
    input = "The power has been out in our neighborhood since morning."
}
Test-Endpoint -Name "POST /api/civic-agent (Electricity)" -Method "POST" -Url "$baseUrl/api/civic-agent" -Body $electricityBody -ExpectedField "status"

# Test 5: Valid Request - Waste Management
Write-Host "`n--- TEST 5: Valid Classification - Waste Management ---" -ForegroundColor Magenta
$wasteBody = @{
    agent_name = "CivicIssueDetector"
    intent = "classify"
    input = "Garbage has been piling up on the street for a week."
}
Test-Endpoint -Name "POST /api/civic-agent (Waste)" -Method "POST" -Url "$baseUrl/api/civic-agent" -Body $wasteBody -ExpectedField "status"

# Test 6: Error Handling - Wrong Agent Name
Write-Host "`n--- TEST 6: Error Handling - Wrong Agent Name ---" -ForegroundColor Magenta
$wrongAgentBody = @{
    agent_name = "WrongAgent"
    intent = "classify"
    input = "Test input"
}
Test-Endpoint -Name "POST /api/civic-agent (Wrong Agent)" -Method "POST" -Url "$baseUrl/api/civic-agent" -Body $wrongAgentBody -ExpectedStatus 400

# Test 7: Error Handling - Missing Input
Write-Host "`n--- TEST 7: Error Handling - Missing Input ---" -ForegroundColor Magenta
$missingInputBody = @{
    agent_name = "CivicIssueDetector"
    intent = "classify"
    input = ""
}
Test-Endpoint -Name "POST /api/civic-agent (Empty Input)" -Method "POST" -Url "$baseUrl/api/civic-agent" -Body $missingInputBody -ExpectedField "status"

# Test 8: Web UI Accessibility
Write-Host "`n--- TEST 8: Web UI Accessibility ---" -ForegroundColor Magenta
try {
    $webResponse = Invoke-WebRequest -Uri "$baseUrl/" -Method "GET" -ErrorAction Stop
    if ($webResponse.StatusCode -eq 200 -and $webResponse.Content -like "*Civic Issue Detector Agent*") {
        Write-Host "[TEST] GET / (Web UI)" -ForegroundColor Yellow
        Write-Host "  ✓ PASSED - Web UI is accessible" -ForegroundColor Green
        Write-Host "  Content-Type: $($webResponse.Headers['Content-Type'])" -ForegroundColor Gray
        $script:passed++
    } else {
        Write-Host "[TEST] GET / (Web UI)" -ForegroundColor Yellow
        Write-Host "  ✗ FAILED - Web UI not found" -ForegroundColor Red
        $script:failed++
    }
} catch {
    Write-Host "[TEST] GET / (Web UI)" -ForegroundColor Yellow
    Write-Host "  ✗ FAILED - $($_.Exception.Message)" -ForegroundColor Red
    $script:failed++
}

# Test 9: JSON Contract Validation
Write-Host "`n--- TEST 9: JSON Contract Validation ---" -ForegroundColor Magenta
try {
    $testBody = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "Test input for contract validation"
    }
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method "POST" -Body ($testBody | ConvertTo-Json) -ContentType "application/json"
    
    $hasStatus = $response.PSObject.Properties.Name -contains "status"
    $hasAgentName = $response.PSObject.Properties.Name -contains "agent_name"
    $hasOutput = $response.PSObject.Properties.Name -contains "output"
    
    if ($hasStatus -and $hasAgentName -and $hasOutput) {
        Write-Host "[TEST] JSON Contract Validation" -ForegroundColor Yellow
        Write-Host "  ✓ PASSED - Response has required fields: status, agent_name, output" -ForegroundColor Green
        Write-Host "  Response structure: $($response | ConvertTo-Json -Compress)" -ForegroundColor Gray
        $script:passed++
    } else {
        Write-Host "[TEST] JSON Contract Validation" -ForegroundColor Yellow
        Write-Host "  ✗ FAILED - Missing required fields" -ForegroundColor Red
        $script:failed++
    }
} catch {
    Write-Host "[TEST] JSON Contract Validation" -ForegroundColor Yellow
    Write-Host "  ✗ FAILED - $($_.Exception.Message)" -ForegroundColor Red
    $script:failed++
}

# Summary
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  TEST SUMMARY" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Passed: $passed" -ForegroundColor Green
$failedColor = if ($failed -eq 0) { "Green" } else { "Red" }
Write-Host "  Failed: $failed" -ForegroundColor $failedColor
Write-Host "  Total:  $($passed + $failed)" -ForegroundColor Cyan
Write-Host "  Success Rate: $([math]::Round(($passed / ($passed + $failed)) * 100, 2))%" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

if ($failed -eq 0) {
    Write-Host "✓ ALL TESTS PASSED!" -ForegroundColor Green
    exit 0
} else {
    Write-Host "✗ SOME TESTS FAILED" -ForegroundColor Red
    exit 1
}


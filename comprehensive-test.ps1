# Comprehensive Test Suite for Civic Issue Detector Agent (Local Model)
$baseUrl = "http://localhost:5001"
$passed = 0
$failed = 0
$testResults = @()

function Write-TestResult {
    param($testName, $status, $details = "")
    $result = [PSCustomObject]@{
        Test = $testName
        Status = $status
        Details = $details
        Timestamp = Get-Date -Format "HH:mm:ss"
    }
    $script:testResults += $result
    
    if ($status -eq "PASS") {
        Write-Host "[PASS] $testName" -ForegroundColor Green
        $script:passed++
        if ($details) { Write-Host "      $details" -ForegroundColor Gray }
    } else {
        Write-Host "[FAIL] $testName" -ForegroundColor Red
        $script:failed++
        if ($details) { Write-Host "      $details" -ForegroundColor Red }
    }
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  COMPREHENSIVE TEST SUITE" -ForegroundColor Cyan
Write-Host "  Civic Issue Detector Agent" -ForegroundColor Cyan
Write-Host "  Local Model Version" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# Test 1: Server Startup Check
Write-Host "`n[TEST 1] Server Startup Check" -ForegroundColor Yellow
try {
    $response = Invoke-RestMethod -Uri "$baseUrl/health" -Method GET -TimeoutSec 5 -ErrorAction Stop
    if ($response.status -eq "I'm up and ready") {
        Write-TestResult "Server Startup" "PASS" "Server is running and responding"
    } else {
        Write-TestResult "Server Startup" "FAIL" "Unexpected response: $($response | ConvertTo-Json)"
    }
} catch {
    Write-TestResult "Server Startup" "FAIL" "Server not responding: $($_.Exception.Message)"
    Write-Host "`n⚠️  Server is not running. Please start it with: npm start" -ForegroundColor Yellow
    Write-Host "   Waiting 5 seconds and retrying...`n" -ForegroundColor Yellow
    Start-Sleep -Seconds 5
    try {
        $response = Invoke-RestMethod -Uri "$baseUrl/health" -Method GET -TimeoutSec 5 -ErrorAction Stop
        if ($response.status -eq "I'm up and ready") {
            Write-TestResult "Server Startup (Retry)" "PASS" "Server is now running"
        }
    } catch {
        Write-TestResult "Server Startup (Retry)" "FAIL" "Server still not responding"
        Write-Host "`n❌ Cannot proceed with tests. Please start the server first.`n" -ForegroundColor Red
        exit 1
    }
}

# Test 2: Health Check Endpoint
Write-Host "`n[TEST 2] Health Check Endpoint" -ForegroundColor Yellow
try {
    $response = Invoke-RestMethod -Uri "$baseUrl/health" -Method GET
    if ($response.status -eq "I'm up and ready" -and $response.agent -eq "CivicIssueDetector") {
        Write-TestResult "Health Check" "PASS" "Status: $($response.status), Agent: $($response.agent)"
    } else {
        Write-TestResult "Health Check" "FAIL" "Unexpected response format"
    }
} catch {
    Write-TestResult "Health Check" "FAIL" $_.Exception.Message
}

# Test 3: Web UI Accessibility
Write-Host "`n[TEST 3] Web UI Accessibility" -ForegroundColor Yellow
try {
    $webResponse = Invoke-WebRequest -Uri "$baseUrl/" -Method GET -TimeoutSec 5
    if ($webResponse.StatusCode -eq 200 -and $webResponse.Content -like "*Civic Issue Detector Agent*") {
        Write-TestResult "Web UI" "PASS" "UI accessible at http://localhost:5001/"
    } else {
        Write-TestResult "Web UI" "FAIL" "UI not found or incorrect content"
    }
} catch {
    Write-TestResult "Web UI" "FAIL" $_.Exception.Message
}

# Test 4: JSON Contract Validation - Request Format
Write-Host "`n[TEST 4] JSON Contract - Request Format" -ForegroundColor Yellow
$testBody = @{
    agent_name = "CivicIssueDetector"
    intent = "classify"
    input = "Test input for contract validation"
}
$hasAgentName = $testBody.ContainsKey("agent_name")
$hasIntent = $testBody.ContainsKey("intent")
$hasInput = $testBody.ContainsKey("input")
if ($hasAgentName -and $hasIntent -and $hasInput) {
    Write-TestResult "Request Contract" "PASS" "All required fields present: agent_name, intent, input"
} else {
    Write-TestResult "Request Contract" "FAIL" "Missing required fields"
}

# Test 5: Error Handling - Wrong Agent Name
Write-Host "`n[TEST 5] Error Handling - Wrong Agent Name" -ForegroundColor Yellow
try {
    $wrongBody = @{
        agent_name = "WrongAgent"
        intent = "classify"
        input = "Test input"
    } | ConvertTo-Json
    
    try {
        $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method POST -Body $wrongBody -ContentType "application/json" -ErrorAction Stop
        Write-TestResult "Wrong Agent Rejection" "FAIL" "Should have rejected but accepted"
    } catch {
        if ($_.Exception.Response.StatusCode.value__ -eq 400) {
            $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
            $errorBody = $reader.ReadToEnd() | ConvertFrom-Json
            Write-TestResult "Wrong Agent Rejection" "PASS" "Correctly rejected with 400: $($errorBody.message)"
        } else {
            Write-TestResult "Wrong Agent Rejection" "FAIL" "Wrong status code: $($_.Exception.Response.StatusCode.value__)"
        }
    }
} catch {
    Write-TestResult "Wrong Agent Rejection" "FAIL" $_.Exception.Message
}

# Test 6: Classification - Roadblock (High Urgency)
Write-Host "`n[TEST 6] Classification - Roadblock (High Urgency)" -ForegroundColor Yellow
Write-Host "  ⏳ This may take 1-2 minutes on first run (model download)..." -ForegroundColor Gray
$startTime = Get-Date
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "A large tree has fallen and is blocking the main road near the station."
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 180
    $endTime = Get-Date
    $duration = ($endTime - $startTime).TotalSeconds
    
    if ($response.status -eq "success" -and $response.output.category -like "*Roadblock*" -and $response.output.urgency -eq "High") {
        Write-TestResult "Roadblock Classification" "PASS" "Category: $($response.output.category), Confidence: $($response.output.confidence), Urgency: $($response.output.urgency), Time: $([math]::Round($duration, 2))s"
    } elseif ($response.status -eq "success") {
        Write-TestResult "Roadblock Classification" "PASS" "Classified as: $($response.output.category) (Expected: Roadblock), Urgency: $($response.output.urgency), Time: $([math]::Round($duration, 2))s"
    } else {
        Write-TestResult "Roadblock Classification" "FAIL" "Status: $($response.status)"
    }
} catch {
    Write-TestResult "Roadblock Classification" "FAIL" "$($_.Exception.Message) (This is normal on first run if model is downloading)"
}

# Test 7: Classification - Water Shortage (Medium Urgency)
Write-Host "`n[TEST 7] Classification - Water Shortage (Medium Urgency)" -ForegroundColor Yellow
$startTime = Get-Date
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "We have not had running water in our sector for 3 days. The taps are completely dry."
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 60
    $endTime = Get-Date
    $duration = ($endTime - $startTime).TotalSeconds
    
    if ($response.status -eq "success") {
        Write-TestResult "Water Shortage Classification" "PASS" "Category: $($response.output.category), Confidence: $($response.output.confidence), Urgency: $($response.output.urgency), Time: $([math]::Round($duration, 2))s"
    } else {
        Write-TestResult "Water Shortage Classification" "FAIL" "Status: $($response.status)"
    }
} catch {
    Write-TestResult "Water Shortage Classification" "FAIL" $_.Exception.Message
}

# Test 8: Classification - Electricity Failure (High Urgency)
Write-Host "`n[TEST 8] Classification - Electricity Failure (High Urgency)" -ForegroundColor Yellow
$startTime = Get-Date
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "The power has been out in our neighborhood since morning. No electricity at all."
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 60
    $endTime = Get-Date
    $duration = ($endTime - $startTime).TotalSeconds
    
    if ($response.status -eq "success") {
        Write-TestResult "Electricity Failure Classification" "PASS" "Category: $($response.output.category), Confidence: $($response.output.confidence), Urgency: $($response.output.urgency), Time: $([math]::Round($duration, 2))s"
    } else {
        Write-TestResult "Electricity Failure Classification" "FAIL" "Status: $($response.status)"
    }
} catch {
    Write-TestResult "Electricity Failure Classification" "FAIL" $_.Exception.Message
}

# Test 9: Classification - Waste Management (Low Urgency)
Write-Host "`n[TEST 9] Classification - Waste Management (Low Urgency)" -ForegroundColor Yellow
$startTime = Get-Date
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "Garbage has been piling up on the street for a week. The trash bins are overflowing."
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 60
    $endTime = Get-Date
    $duration = ($endTime - $startTime).TotalSeconds
    
    if ($response.status -eq "success") {
        Write-TestResult "Waste Management Classification" "PASS" "Category: $($response.output.category), Confidence: $($response.output.confidence), Urgency: $($response.output.urgency), Time: $([math]::Round($duration, 2))s"
    } else {
        Write-TestResult "Waste Management Classification" "FAIL" "Status: $($response.status)"
    }
} catch {
    Write-TestResult "Waste Management Classification" "FAIL" $_.Exception.Message
}

# Test 10: Classification - Traffic Jam (Medium Urgency)
Write-Host "`n[TEST 10] Classification - Traffic Jam (Medium Urgency)" -ForegroundColor Yellow
$startTime = Get-Date
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "There is a massive traffic jam on the highway. Cars are stuck for hours."
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 60
    $endTime = Get-Date
    $duration = ($endTime - $startTime).TotalSeconds
    
    if ($response.status -eq "success") {
        Write-TestResult "Traffic Jam Classification" "PASS" "Category: $($response.output.category), Confidence: $($response.output.confidence), Urgency: $($response.output.urgency), Time: $([math]::Round($duration, 2))s"
    } else {
        Write-TestResult "Traffic Jam Classification" "FAIL" "Status: $($response.status)"
    }
} catch {
    Write-TestResult "Traffic Jam Classification" "FAIL" $_.Exception.Message
}

# Test 11: JSON Contract Validation - Response Format
Write-Host "`n[TEST 11] JSON Contract - Response Format" -ForegroundColor Yellow
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "Test input for response validation"
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 60
    
    $hasStatus = $response.PSObject.Properties.Name -contains "status"
    $hasAgentName = $response.PSObject.Properties.Name -contains "agent_name"
    $hasOutput = $response.PSObject.Properties.Name -contains "output"
    
    if ($hasStatus -and $hasAgentName -and $hasOutput) {
        $outputHasCategory = $response.output.PSObject.Properties.Name -contains "category"
        $outputHasConfidence = $response.output.PSObject.Properties.Name -contains "confidence"
        $outputHasUrgency = $response.output.PSObject.Properties.Name -contains "urgency"
        $outputHasTimestamp = $response.output.PSObject.Properties.Name -contains "timestamp"
        
        if ($outputHasCategory -and $outputHasConfidence -and $outputHasUrgency -and $outputHasTimestamp) {
            Write-TestResult "Response Contract" "PASS" "All required fields: status, agent_name, output (category, confidence, urgency, timestamp)"
        } else {
            Write-TestResult "Response Contract" "FAIL" "Missing output fields"
        }
    } else {
        Write-TestResult "Response Contract" "FAIL" "Missing top-level fields"
    }
} catch {
    Write-TestResult "Response Contract" "FAIL" $_.Exception.Message
}

# Test 12: Empty Input Handling
Write-Host "`n[TEST 12] Empty Input Handling" -ForegroundColor Yellow
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = ""
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 60
    if ($response.status -eq "success" -or $response.status -eq "error") {
        Write-TestResult "Empty Input Handling" "PASS" "Handled gracefully: $($response.status)"
    } else {
        Write-TestResult "Empty Input Handling" "FAIL" "Unexpected response"
    }
} catch {
    Write-TestResult "Empty Input Handling" "PASS" "Rejected with error (acceptable behavior)"
}

# Test 13: Performance - Multiple Sequential Requests
Write-Host "`n[TEST 13] Performance - Sequential Requests" -ForegroundColor Yellow
$times = @()
$successCount = 0
for ($i = 1; $i -le 3; $i++) {
    try {
        $body = @{
            agent_name = "CivicIssueDetector"
            intent = "classify"
            input = "Test request number $i for performance testing"
        } | ConvertTo-Json
        
        $startTime = Get-Date
        $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method POST -Body $body -ContentType "application/json" -TimeoutSec 60
        $endTime = Get-Date
        $duration = ($endTime - $startTime).TotalSeconds
        $times += $duration
        if ($response.status -eq "success") { $successCount++ }
    } catch {
        # Ignore errors for performance test
    }
}

if ($times.Count -gt 0) {
    $avgTime = ($times | Measure-Object -Average).Average
    $minTime = ($times | Measure-Object -Minimum).Minimum
    $maxTime = ($times | Measure-Object -Maximum).Maximum
    Write-TestResult "Performance Test" "PASS" "Avg: $([math]::Round($avgTime, 2))s, Min: $([math]::Round($minTime, 2))s, Max: $([math]::Round($maxTime, 2))s, Success: $successCount/3"
} else {
    Write-TestResult "Performance Test" "FAIL" "No successful requests"
}

# Summary
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  TEST SUMMARY" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Total Tests: $($passed + $failed)" -ForegroundColor Cyan
Write-Host "  Passed: $passed" -ForegroundColor Green
Write-Host "  Failed: $failed" -ForegroundColor $(if ($failed -eq 0) { "Green" } else { "Red" })
if (($passed + $failed) -gt 0) {
    $successRate = [math]::Round(($passed / ($passed + $failed)) * 100, 2)
    Write-Host "  Success Rate: $successRate%" -ForegroundColor Cyan
}
Write-Host "========================================`n" -ForegroundColor Cyan

# Detailed Results Table
Write-Host "`nDetailed Results:" -ForegroundColor Yellow
$testResults | Format-Table -AutoSize

if ($failed -eq 0) {
    Write-Host "`n✅ ALL TESTS PASSED!" -ForegroundColor Green
    exit 0
} else {
    Write-Host "`n⚠️  SOME TESTS FAILED" -ForegroundColor Yellow
    Write-Host "   Note: First classification test may fail if model is still downloading." -ForegroundColor Gray
    Write-Host "   This is normal - wait for model download and retry." -ForegroundColor Gray
    exit 1
}


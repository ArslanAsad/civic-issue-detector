# Simple Test Suite for Civic Issue Detector Agent
$baseUrl = "http://localhost:5001"
$passed = 0
$failed = 0

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  CIVIC ISSUE DETECTOR AGENT - TESTS" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# Test 1: Health Check
Write-Host "[TEST 1] Health Check Endpoint" -ForegroundColor Yellow
try {
    $response = Invoke-RestMethod -Uri "$baseUrl/health" -Method "GET"
    if ($response.status -eq "I'm up and ready") {
        Write-Host "  [PASS] PASSED" -ForegroundColor Green
        Write-Host "  Response: $($response | ConvertTo-Json -Compress)" -ForegroundColor Gray
        $passed++
    } else {
        Write-Host "  [FAIL] FAILED" -ForegroundColor Red
        $failed++
    }
} catch {
    Write-Host "  ✗ FAILED - $($_.Exception.Message)" -ForegroundColor Red
    $failed++
}

# Test 2: Valid Classification - Roadblock
Write-Host "`n[TEST 2] Classification - Roadblock" -ForegroundColor Yellow
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "A large tree has fallen and is blocking the main road near the station."
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method "POST" -Body $body -ContentType "application/json"
    if ($response.status -eq "success" -and $response.output) {
        Write-Host "  [PASS] PASSED" -ForegroundColor Green
        Write-Host "  Category: $($response.output.category), Confidence: $($response.output.confidence), Urgency: $($response.output.urgency)" -ForegroundColor Gray
        $passed++
    } else {
        Write-Host "  [FAIL] FAILED" -ForegroundColor Red
        $failed++
    }
} catch {
    Write-Host "  ✗ FAILED - $($_.Exception.Message)" -ForegroundColor Red
    if ($_.Exception.Response) {
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $errorBody = $reader.ReadToEnd()
        Write-Host "  Error: $errorBody" -ForegroundColor Red
    }
    $failed++
}

# Test 3: Valid Classification - Water
Write-Host "`n[TEST 3] Classification - Water Shortage" -ForegroundColor Yellow
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "We have not had running water in our sector for 3 days."
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method "POST" -Body $body -ContentType "application/json"
    if ($response.status -eq "success") {
        Write-Host "  [PASS] PASSED" -ForegroundColor Green
        Write-Host "  Category: $($response.output.category), Urgency: $($response.output.urgency)" -ForegroundColor Gray
        $passed++
    } else {
        Write-Host "  [FAIL] FAILED" -ForegroundColor Red
        $failed++
    }
} catch {
    Write-Host "  ✗ FAILED - $($_.Exception.Message)" -ForegroundColor Red
    $failed++
}

# Test 4: Error Handling - Wrong Agent Name
Write-Host "`n[TEST 4] Error Handling - Wrong Agent Name" -ForegroundColor Yellow
$body = @{
    agent_name = "WrongAgent"
    intent = "classify"
    input = "Test input"
} | ConvertTo-Json

try {
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method "POST" -Body $body -ContentType "application/json"
        Write-Host "  [FAIL] FAILED - Should have returned error" -ForegroundColor Red
    $failed++
} catch {
    if ($_.Exception.Response -and $_.Exception.Response.StatusCode.value__ -eq 400) {
            Write-Host "  [PASS] PASSED - Correctly rejected wrong agent name" -ForegroundColor Green
        $passed++
    } else {
        Write-Host "  ✗ FAILED - $($_.Exception.Message)" -ForegroundColor Red
        $failed++
    }
}

# Test 5: JSON Contract Validation
Write-Host "`n[TEST 5] JSON Contract Validation" -ForegroundColor Yellow
try {
    $body = @{
        agent_name = "CivicIssueDetector"
        intent = "classify"
        input = "Test input for validation"
    } | ConvertTo-Json
    
    $response = Invoke-RestMethod -Uri "$baseUrl/api/civic-agent" -Method "POST" -Body $body -ContentType "application/json"
    
    $hasStatus = $response.PSObject.Properties.Name -contains "status"
    $hasAgentName = $response.PSObject.Properties.Name -contains "agent_name"
    $hasOutput = $response.PSObject.Properties.Name -contains "output"
    
    if ($hasStatus -and $hasAgentName -and $hasOutput) {
        Write-Host "  [PASS] PASSED - All required fields present" -ForegroundColor Green
        Write-Host "  Fields: status, agent_name, output" -ForegroundColor Gray
        $passed++
    } else {
        Write-Host "  ✗ FAILED - Missing required fields" -ForegroundColor Red
        $failed++
    }
} catch {
    Write-Host "  ✗ FAILED - $($_.Exception.Message)" -ForegroundColor Red
    $failed++
}

# Test 6: Web UI
Write-Host "`n[TEST 6] Web UI Accessibility" -ForegroundColor Yellow
try {
    $webResponse = Invoke-WebRequest -Uri "$baseUrl/" -Method "GET"
    if ($webResponse.StatusCode -eq 200 -and $webResponse.Content -like "*Civic Issue Detector Agent*") {
        Write-Host "  [PASS] PASSED - Web UI is accessible" -ForegroundColor Green
        $passed++
    } else {
        Write-Host "  [FAIL] FAILED" -ForegroundColor Red
        $failed++
    }
} catch {
    Write-Host "  ✗ FAILED - $($_.Exception.Message)" -ForegroundColor Red
    $failed++
}

# Summary
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  TEST SUMMARY" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Passed: $passed" -ForegroundColor Green
if ($failed -eq 0) {
    Write-Host "  Failed: $failed" -ForegroundColor Green
} else {
    Write-Host "  Failed: $failed" -ForegroundColor Red
}
$total = $passed + $failed
Write-Host "  Total:  $total" -ForegroundColor Cyan
if ($total -gt 0) {
    $successRate = [math]::Round(($passed / $total) * 100, 2)
    Write-Host "  Success Rate: $successRate%" -ForegroundColor Cyan
}
Write-Host "========================================`n" -ForegroundColor Cyan

if ($failed -eq 0) {
    Write-Host "ALL TESTS PASSED!" -ForegroundColor Green
} else {
    Write-Host "SOME TESTS FAILED" -ForegroundColor Red
}


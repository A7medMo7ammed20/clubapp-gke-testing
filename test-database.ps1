# Database Testing Script for NestJS + MongoDB Atlas
# Usage: .\test-database.ps1 [base-url]

param(
    [string]$BaseUrl = "http://localhost:3000"
)

Write-Host "🚀 Starting Database Tests..." -ForegroundColor Cyan
Write-Host "Base URL: $BaseUrl" -ForegroundColor Gray

# Test 1: Database Connection
Write-Host "`n1️⃣ Testing database connection..." -ForegroundColor Yellow
try {
    $connectionTest = Invoke-RestMethod -Uri "$BaseUrl/test-items/connection/test" -Method GET
    Write-Host "✅ Connection: $($connectionTest.status)" -ForegroundColor Green
    if ($connectionTest.details) {
        Write-Host "   Database: $($connectionTest.details.database)" -ForegroundColor Gray
        Write-Host "   Collections: $($connectionTest.details.collections)" -ForegroundColor Gray
    }
} catch {
    Write-Host "❌ Connection failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# Test 2: Create Sample Data
Write-Host "`n2️⃣ Creating sample test data..." -ForegroundColor Yellow
try {
    $seedResponse = Invoke-RestMethod -Uri "$BaseUrl/test-items/seed" -Method POST
    Write-Host "✅ Created $($seedResponse.data.Count) test items" -ForegroundColor Green
} catch {
    Write-Host "❌ Seed failed: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 3: Read Data
Write-Host "`n3️⃣ Reading all items..." -ForegroundColor Yellow
try {
    $items = Invoke-RestMethod -Uri "$BaseUrl/test-items" -Method GET
    Write-Host "✅ Found $($items.data.Count) items in database" -ForegroundColor Green
} catch {
    Write-Host "❌ Read failed: $($_.Exception.Message)" -ForegroundColor Red
}

# Test 4: Create New Item
Write-Host "`n4️⃣ Creating new test item..." -ForegroundColor Yellow
try {
    $newItem = @{
        name = "Database Test Item"
        description = "Created by automated test script"
        value = 99.99
        isActive = $true
        tags = @("automated", "test", "database")
        metadata = @{ 
            source = "test-script"
            timestamp = Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ"
            testId = [System.Guid]::NewGuid().ToString()
        }
    } | ConvertTo-Json -Depth 3

    $createResponse = Invoke-RestMethod -Uri "$BaseUrl/test-items" -Method POST -Body $newItem -ContentType "application/json"
    $itemId = $createResponse.data._id
    Write-Host "✅ Created item with ID: $itemId" -ForegroundColor Green
    
    # Test 5: Update Item
    Write-Host "`n5️⃣ Updating the test item..." -ForegroundColor Yellow
    $updateData = @{
        description = "Updated by automated test script"
        value = 199.99
        metadata = @{
            source = "test-script"
            timestamp = Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ"
            updated = $true
        }
    } | ConvertTo-Json -Depth 3

    $updateResponse = Invoke-RestMethod -Uri "$BaseUrl/test-items/$itemId" -Method PATCH -Body $updateData -ContentType "application/json"
    Write-Host "✅ Updated item: $($updateResponse.data.name)" -ForegroundColor Green

    # Test 6: Read Specific Item
    Write-Host "`n6️⃣ Reading specific item..." -ForegroundColor Yellow
    $specificItem = Invoke-RestMethod -Uri "$BaseUrl/test-items/$itemId" -Method GET
    Write-Host "✅ Retrieved item: $($specificItem.data.name) (Value: $($specificItem.data.value))" -ForegroundColor Green

    # Test 7: Search
    Write-Host "`n7️⃣ Searching for items..." -ForegroundColor Yellow
    $searchResponse = Invoke-RestMethod -Uri "$BaseUrl/test-items/search?q=automated" -Method GET
    Write-Host "✅ Search found $($searchResponse.Count) items" -ForegroundColor Green

    # Test 8: Statistics
    Write-Host "`n8️⃣ Getting database statistics..." -ForegroundColor Yellow
    $stats = Invoke-RestMethod -Uri "$BaseUrl/test-items/stats" -Method GET
    Write-Host "✅ Database Stats:" -ForegroundColor Green
    Write-Host "   Total Items: $($stats.totalItems)" -ForegroundColor Gray
    Write-Host "   Active Items: $($stats.activeItems)" -ForegroundColor Gray
    Write-Host "   Total Value: $($stats.totalValue)" -ForegroundColor Gray
    Write-Host "   Average Value: $([Math]::Round($stats.averageValue, 2))" -ForegroundColor Gray

    # Test 9: Delete Item
    Write-Host "`n9️⃣ Deleting test item..." -ForegroundColor Yellow
    $deleteResponse = Invoke-RestMethod -Uri "$BaseUrl/test-items/$itemId" -Method DELETE
    Write-Host "✅ $($deleteResponse.message)" -ForegroundColor Green

} catch {
    Write-Host "❌ Operation failed: $($_.Exception.Message)" -ForegroundColor Red
}

# Final Statistics
Write-Host "`n📊 Final database statistics..." -ForegroundColor Yellow
try {
    $finalStats = Invoke-RestMethod -Uri "$BaseUrl/test-items/stats" -Method GET
    Write-Host "✅ Final Stats - Total: $($finalStats.totalItems), Active: $($finalStats.activeItems)" -ForegroundColor Green
} catch {
    Write-Host "❌ Could not get final stats" -ForegroundColor Red
}

Write-Host "`n🎉 Database testing completed!" -ForegroundColor Cyan
Write-Host "Check your MongoDB Atlas dashboard to see the data operations." -ForegroundColor Gray

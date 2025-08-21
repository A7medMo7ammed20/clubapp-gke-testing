# Database Testing Guide - NestJS + MongoDB Atlas

This guide provides comprehensive testing for your NestJS application's database read/write operations with MongoDB Atlas.

## 🚀 Quick Start

### 1. First, test your application locally:
```bash
# Install dependencies
npm install

# Run the application
npm run start:dev
```

### 2. Test database connection:
```bash
curl http://localhost:3000/test-items/connection/test
```

## 📋 Available Test Endpoints

Your application now includes comprehensive database testing endpoints:

### **Health & Connection**
- `GET /health` - Basic health check
- `GET /test-items/connection/test` - MongoDB connection test

### **Database Read Operations**
- `GET /test-items` - Get all items (supports ?limit=50)
- `GET /test-items/:id` - Get specific item by ID
- `GET /test-items/stats` - Get database statistics
- `GET /test-items/search?q=query` - Search items

### **Database Write Operations**
- `POST /test-items` - Create single item
- `POST /test-items/bulk` - Create multiple items
- `POST /test-items/seed` - Create sample test data
- `PATCH /test-items/:id` - Update existing item
- `DELETE /test-items/:id` - Delete specific item

## 🧪 Testing Commands

### **PowerShell Testing Commands:**

```powershell
# 1. Test database connection
$response = Invoke-RestMethod -Uri "http://localhost:3000/test-items/connection/test" -Method GET
Write-Host "Database Connection: $($response.status)" -ForegroundColor Green

# 2. Create sample test data
$seedResponse = Invoke-RestMethod -Uri "http://localhost:3000/test-items/seed" -Method POST
Write-Host "Created $($seedResponse.data.Count) test items" -ForegroundColor Green

# 3. Read all items
$items = Invoke-RestMethod -Uri "http://localhost:3000/test-items" -Method GET
Write-Host "Found $($items.data.Count) items in database" -ForegroundColor Green

# 4. Create a new item
$newItem = @{
    name = "PowerShell Test Item"
    description = "Created via PowerShell script"
    value = 123.45
    isActive = $true
    tags = @("powershell", "test", "api")
    metadata = @{ 
        source = "powershell-script"
        timestamp = Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ"
    }
} | ConvertTo-Json -Depth 3

$createResponse = Invoke-RestMethod -Uri "http://localhost:3000/test-items" -Method POST -Body $newItem -ContentType "application/json"
$itemId = $createResponse.data._id
Write-Host "Created item with ID: $itemId" -ForegroundColor Green

# 5. Update the item
$updateData = @{
    description = "Updated via PowerShell script"
    value = 456.78
} | ConvertTo-Json

$updateResponse = Invoke-RestMethod -Uri "http://localhost:3000/test-items/$itemId" -Method PATCH -Body $updateData -ContentType "application/json"
Write-Host "Updated item: $($updateResponse.data.name)" -ForegroundColor Green

# 6. Search for items
$searchResponse = Invoke-RestMethod -Uri "http://localhost:3000/test-items/search?q=PowerShell" -Method GET
Write-Host "Search found $($searchResponse.Count) items" -ForegroundColor Green

# 7. Get database statistics
$stats = Invoke-RestMethod -Uri "http://localhost:3000/test-items/stats" -Method GET
Write-Host "Database Stats: Total=$($stats.totalItems), Active=$($stats.activeItems), Total Value=$($stats.totalValue)" -ForegroundColor Green

# 8. Delete the test item
$deleteResponse = Invoke-RestMethod -Uri "http://localhost:3000/test-items/$itemId" -Method DELETE
Write-Host "Deleted: $($deleteResponse.message)" -ForegroundColor Green
```

### **Bash Testing Commands:**

```bash
#!/bin/bash

BASE_URL="http://localhost:3000"

echo "🔗 Testing database connection..."
curl -s "$BASE_URL/test-items/connection/test" | jq '.status'

echo "📊 Creating sample data..."
curl -s -X POST "$BASE_URL/test-items/seed" | jq '.message'

echo "📖 Reading all items..."
curl -s "$BASE_URL/test-items" | jq '.data | length'

echo "➕ Creating new item..."
NEW_ITEM_RESPONSE=$(curl -s -X POST "$BASE_URL/test-items" \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Bash Test Item",
    "description": "Created via bash script",
    "value": 789.12,
    "isActive": true,
    "tags": ["bash", "test", "api"],
    "metadata": {
      "source": "bash-script",
      "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"
    }
  }')

ITEM_ID=$(echo $NEW_ITEM_RESPONSE | jq -r '.data._id')
echo "Created item with ID: $ITEM_ID"

echo "✏️ Updating item..."
curl -s -X PATCH "$BASE_URL/test-items/$ITEM_ID" \
  -H "Content-Type: application/json" \
  -d '{
    "description": "Updated via bash script",
    "value": 999.99
  }' | jq '.message'

echo "🔍 Searching items..."
curl -s "$BASE_URL/test-items/search?q=Bash" | jq 'length'

echo "📊 Database statistics..."
curl -s "$BASE_URL/test-items/stats" | jq '{totalItems, activeItems, totalValue}'

echo "🗑️ Deleting test item..."
curl -s -X DELETE "$BASE_URL/test-items/$ITEM_ID" | jq '.message'

echo "✅ Database testing completed!"
```

## 🌐 Testing with Kubernetes (Port Forward)

### **Test your application running in Kubernetes:**

```powershell
# Port forward to your Kubernetes service
kubectl -n clubapp-staging port-forward svc/clubapp-backend 3000:80

# Now run the same tests against localhost:3000
# The PowerShell commands above will work
```

### **Test directly against Kubernetes service:**

```bash
# Get the service details
kubectl -n clubapp-staging get svc clubapp-backend

# If you have an ingress or LoadBalancer, use that URL
# Otherwise, use port-forwarding as shown above
```

## 📊 Performance Testing

### **Load Testing with Multiple Requests:**

```powershell
# Bulk create test
$bulkData = @()
for ($i = 1; $i -le 10; $i++) {
    $bulkData += @{
        name = "Bulk Item $i"
        description = "Performance test item #$i"
        value = [System.Math]::Round((Get-Random -Minimum 1 -Maximum 1000) + (Get-Random) * 0.99, 2)
        isActive = $true
        tags = @("bulk", "performance", "test")
        metadata = @{ 
            batch = "performance-test"
            index = $i
        }
    }
}

$bulkJson = $bulkData | ConvertTo-Json -Depth 3
$bulkResponse = Invoke-RestMethod -Uri "http://localhost:3000/test-items/bulk" -Method POST -Body $bulkJson -ContentType "application/json"
Write-Host "Created $($bulkResponse.data.Count) items in bulk" -ForegroundColor Green
```

## 🚨 Error Testing

### **Test Error Scenarios:**

```powershell
# Test invalid data
try {
    $invalidItem = @{ name = ""; value = -1 } | ConvertTo-Json
    Invoke-RestMethod -Uri "http://localhost:3000/test-items" -Method POST -Body $invalidItem -ContentType "application/json"
} catch {
    Write-Host "Validation error caught (expected): $($_.Exception.Message)" -ForegroundColor Yellow
}

# Test non-existent item
try {
    Invoke-RestMethod -Uri "http://localhost:3000/test-items/507f1f77bcf86cd799439011" -Method GET
} catch {
    Write-Host "Not found error caught (expected): $($_.Exception.Message)" -ForegroundColor Yellow
}
```

## 📈 Monitoring Database Operations

### **Check MongoDB Atlas Dashboard:**
1. Go to [MongoDB Atlas Console](https://cloud.mongodb.com)
2. Navigate to your cluster
3. Check the **Metrics** tab for:
   - Operations per second
   - Document reads/writes
   - Connection usage

### **Application Logs:**
```powershell
# Check application logs
kubectl -n clubapp-staging logs -f deployment/clubapp-backend
```

## 🔧 Troubleshooting

### **Common Issues:**

1. **Connection Timeout:**
   ```bash
   # Check if MongoDB Atlas IP whitelist includes your cluster CIDR
   curl http://localhost:3000/test-items/connection/test
   ```

2. **Authentication Errors:**
   ```bash
   # Verify your MongoDB credentials in .app.env.staging
   kubectl -n clubapp-staging describe secret app-env
   ```

3. **Validation Errors:**
   ```bash
   # Check the validation schema in src/validation.ts
   # Ensure all required fields are provided
   ```

## 📋 Test Checklist

- [ ] Database connection successful
- [ ] Can create single items
- [ ] Can create bulk items
- [ ] Can read all items
- [ ] Can read specific items by ID
- [ ] Can update items
- [ ] Can delete items
- [ ] Search functionality works
- [ ] Statistics endpoint returns data
- [ ] Error handling works correctly
- [ ] Performance is acceptable

## 🎯 Expected Results

After running all tests, you should see:
- ✅ Successful database connections
- ✅ Data persistence across operations
- ✅ Fast query responses (< 100ms for simple queries)
- ✅ Proper error handling for invalid data
- ✅ Consistent data structure in MongoDB Atlas

Your NestJS application is now fully equipped for comprehensive database testing!

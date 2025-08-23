import pymongo

client = pymongo.MongoClient(
    "mongodb+srv://ahmed-hatem:rKxq4KbK2fSycypHCRbjuEN4@clubapp-atlas-staging.eznzog.mongodb.net/clubapp_staging"
)
db = client.test_database
print("Connected to MongoDB successfully!")
print("Databases:", client.list_database_names())
# Run this script to set up the Itemize Stack environment

echo "Setting up Itemize Stack environment..."

# Create data directory if it doesn't exist
echo "Creating data directory..."
mkdir -p data
chmod 777 data

# Create empty database file if it doesn't exist
echo "Creating database file..."
touch data/app.db
chmod 666 data/app.db

echo "Setup complete. You can now run 'docker-compose up -d' to start the services."

# Note: The ./data directory must be writable by the container user (UID 1001). If you encounter permission errors, run: chmod 777 data
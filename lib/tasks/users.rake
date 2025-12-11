# Rake Task: User Creation
#
# This task allows you to create users from the command line with proper validation.
#
# Usage:
#   rake users:create[email,password,role,time_zone]
#
# Arguments:
#   email      - User's email address (required)
#   password   - User's password (required, must meet Devise requirements)
#   role       - User role: 'read_only', 'reviewer', or 'admin' (required)
#   time_zone  - Time zone identifier (optional, defaults to UTC if not provided)
#
# Examples:
#   # Create an admin user
#   rake users:create[admin@example.com,SecurePass123,admin,America/New_York]
#
#   # Create a reviewer user
#   rake users:create[reviewer@example.com,SecurePass123,reviewer,Europe/London]
#
#   # Create a read-only user with default timezone
#   rake users:create[readonly@example.com,SecurePass123,read_only]
#
# Valid Roles:
#   - read_only: Can only view disputes (no modifications)
#   - reviewer:  Can view and modify disputes (transition states, manage evidence)
#   - admin:     Full access including reports and system administration
#
# Valid Time Zones:
#   - TZInfo format: America/New_York, Europe/London, Asia/Tokyo, UTC, etc.
#   - Rails time zone names: "Eastern Time (US & Canada)", "Pacific Time (US & Canada)", etc.
#
# Notes:
#   - Email must be unique (task will fail if user already exists)
#   - Password must meet Devise's password requirements (minimum length, etc.)
#   - All validations are performed before user creation
#   - Task will exit with error code 1 if validation fails

namespace :users do
  desc "Create a new user with email, password, role, and time_zone"
  desc "Usage: rake users:create[email@example.com,password123,admin,America/New_York]"
  task :create, [:email, :password, :role, :time_zone] => :environment do |_t, args|
    email = args[:email]
    password = args[:password]
    role = args[:role]
    time_zone = args[:time_zone]

    # Validate required arguments
    if email.blank?
      puts "❌ Error: Email is required"
      puts "Usage: rake users:create[email@example.com,password123,admin,America/New_York]"
      exit 1
    end

    if password.blank?
      puts "❌ Error: Password is required"
      puts "Usage: rake users:create[email@example.com,password123,admin,America/New_York]"
      exit 1
    end

    if role.blank?
      puts "❌ Error: Role is required"
      puts "Usage: rake users:create[email@example.com,password123,admin,America/New_York]"
      exit 1
    end

    # Validate role
    valid_roles = User.roles.keys
    unless valid_roles.include?(role)
      puts "❌ Error: Invalid role '#{role}'"
      puts "Valid roles are: #{valid_roles.join(', ')}"
      exit 1
    end

    # Validate time zone (if provided)
    if time_zone.present?
      # Check if it's a valid time zone
      valid_tz = begin
        TZInfo::Timezone.get(time_zone)
        true
      rescue TZInfo::InvalidTimezoneIdentifier
        # Check if it's a Rails time zone name
        ActiveSupport::TimeZone.all.any? { |tz| tz.name == time_zone }
      end

      unless valid_tz
        puts "❌ Error: Invalid time zone '#{time_zone}'"
        puts "Valid time zones include: America/New_York, Europe/London, Asia/Tokyo, UTC, etc."
        puts "Or use Rails time zone names like: Eastern Time (US & Canada), Pacific Time (US & Canada)"
        exit 1
      end
    end

    # Check if user already exists
    if User.exists?(email: email)
      puts "❌ Error: User with email '#{email}' already exists"
      exit 1
    end

    # Create user
    begin
      user_attributes = {
        email: email,
        password: password,
        password_confirmation: password,
        role: role
      }

      # Only set time_zone if provided (otherwise database default "UTC" will be used)
      user_attributes[:time_zone] = time_zone if time_zone.present?

      user = User.create!(user_attributes)

      puts "✅ User created successfully!"
      puts "   Email: #{user.email}"
      puts "   Role: #{user.role}"
      puts "   Time Zone: #{user.time_zone || 'UTC (default)'}"
    rescue ActiveRecord::RecordInvalid => e
      puts "❌ Error creating user: #{e.message}"
      puts "   Validation errors: #{e.record.errors.full_messages.join(', ')}"
      exit 1
    end
  end
end

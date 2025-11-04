#!/usr/bin/env ruby

require 'xcodeproj'

# Open the Xcode project
project_path = 'openCVRN.xcodeproj'
project = Xcodeproj::Project.open(project_path)

# Get the main target
target = project.targets.first

# Find the OpenCV group (or create it)
opencv_group = project.main_group.groups.find { |g| g.name == 'OpenCV' }
if opencv_group.nil?
  opencv_group = project.main_group.new_group('OpenCV', 'OpenCV')
end

# Files to add
files_to_add = [
  'OpenCV/CapturedFrame.h',
  'OpenCV/CapturedFrame.m',
  'OpenCV/CaptureBufferManager.h',
  'OpenCV/CaptureBufferManager.m',
  'OpenCV/AlignmentDetector.h',
  'OpenCV/AlignmentDetector.m',
  'OpenCV/DirectionValidator.h',
  'OpenCV/DirectionValidator.m'
]

puts "Adding files to Xcode project..."

files_to_add.each do |file_path|
  # Check if file already exists in project
  existing_file = opencv_group.files.find { |f| f.path == File.basename(file_path) }

  if existing_file
    puts "  ⚠️  #{file_path} already in project, skipping..."
    next
  end

  # Add file reference
  file_ref = opencv_group.new_reference(file_path)

  # Add .m files to compile sources
  if file_path.end_with?('.m')
    target.add_file_references([file_ref])
    puts "  ✅ Added #{file_path} to compile sources"
  else
    puts "  ✅ Added #{file_path} as header"
  end
end

# Save the project
project.save

puts "\n✨ Done! Files added to Xcode project."
puts "Next steps:"
puts "  1. cd ios"
puts "  2. pod install"
puts "  3. open openCVRN.xcworkspace"
puts "  4. Build the project (Cmd+B)"

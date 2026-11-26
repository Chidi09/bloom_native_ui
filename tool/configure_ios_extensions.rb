#!/usr/bin/env ruby
# frozen_string_literal: true

require 'fileutils'
require 'optparse'
require 'pathname'

begin
  require 'xcodeproj'
rescue LoadError
  pod_binary = `command -v pod`.strip
  unless pod_binary.empty?
    pod_root = File.dirname(File.dirname(File.realpath(pod_binary)))
    pod_libexec = File.join(pod_root, 'libexec')
    ENV['GEM_PATH'] = [ENV['GEM_PATH'], pod_libexec].compact.reject(&:empty?).join(File::PATH_SEPARATOR)
    Gem.clear_paths
  end
  require 'xcodeproj'
end

class ExtensionSetupError < StandardError; end

def fail_setup(message)
  raise ExtensionSetupError, message
end

options = {}
OptionParser.new do |parser|
  parser.banner = <<~BANNER
    Usage: ruby tool/configure_ios_extensions.rb \\
      --project ios/Runner.xcodeproj --target Runner \\
      --bundle-id com.example.app.BloomWidgets --app-group group.com.example.app

    Creates a WidgetKit extension target and wires its sources, App Group,
    Live Activities support, App Shortcuts, and App Intents into the project.
  BANNER
  parser.on('--project PATH', 'Host .xcodeproj path') { |value| options[:project] = value }
  parser.on('--target NAME', 'Existing host application target') { |value| options[:target] = value }
  parser.on('--bundle-id ID', 'New widget extension bundle identifier') { |value| options[:bundle_id] = value }
  parser.on('--app-group ID', 'Provisioned App Group identifier') { |value| options[:app_group] = value }
end.parse!

required = %i[project target bundle_id app_group]
missing = required.reject { |key| options[key] && !options[key].empty? }
fail_setup("Missing required options: #{missing.map { |key| "--#{key.to_s.tr('_', '-')}" }.join(', ')}") unless missing.empty?

bundle_pattern = /\A[a-zA-Z0-9]+(?:[.-][a-zA-Z0-9]+)+\z/
fail_setup('--bundle-id must be a reverse-DNS identifier.') unless options[:bundle_id].match?(bundle_pattern)
fail_setup('--app-group must begin with group. and contain a reverse-DNS identifier.') unless options[:app_group].match?(/\Agroup\.[a-zA-Z0-9]+(?:[.-][a-zA-Z0-9]+)+\z/)

project_path = File.expand_path(options[:project])
fail_setup("Project not found: #{project_path}") unless File.directory?(project_path) && project_path.end_with?('.xcodeproj')
project_root = File.dirname(project_path)
project_file = File.join(project_path, 'project.pbxproj')
fail_setup("Project file not found: #{project_file}") unless File.file?(project_file)

extension_name = 'BloomWidgetExtension'
extension_dir = File.join(project_root, extension_name)
fail_setup("Refusing to overwrite existing output folder: #{extension_dir}") if File.exist?(extension_dir)

template_root = File.expand_path('../ios/Extensions/templates', __dir__)
activity_source = File.expand_path('../ios/bloom_native_ui/Sources/bloom_native_ui/BloomNativeActivityAttributes.swift', __dir__)
privacy_source = File.expand_path('../ios/bloom_native_ui/Sources/bloom_native_ui/PrivacyInfo.xcprivacy', __dir__)
template_names = %w[BloomNativeWidgets.swift BloomSetValueIntent.swift BloomAppShortcuts.swift BloomSnippetIntent.swift BloomWidgetContent.swift BloomWidgetActions.swift]
missing_sources = (template_names.map { |name| File.join(template_root, name) } + [activity_source, privacy_source])
  .reject { |path| File.file?(path) }
fail_setup("Required template/source file missing: #{missing_sources.join(', ')}") unless missing_sources.empty?

project_file_original = File.binread(project_file)
project = Xcodeproj::Project.open(project_path)
host = project.targets.find { |target| target.name == options[:target] }
fail_setup("Host target not found: #{options[:target]}") unless host
fail_setup("Host target #{host.name} is not an application target.") unless host.product_type == 'com.apple.product-type.application'
fail_setup("Target already exists: #{extension_name}") if project.targets.any? { |target| target.name == extension_name }
fail_setup("An existing target already produces #{extension_name}.appex.") if project.targets.any? { |target| target.product_reference&.path == "#{extension_name}.appex" }

host_bundle_ids = host.build_configurations.map { |config| config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] }.compact.uniq
fail_setup('Host target must have one literal PRODUCT_BUNDLE_IDENTIFIER across its configurations.') unless host_bundle_ids.length == 1 && host_bundle_ids.first !~ /\$\(/
host_bundle_id = host_bundle_ids.first
fail_setup("Extension bundle id must be a child of host bundle id #{host_bundle_id}.") unless options[:bundle_id].start_with?("#{host_bundle_id}.")

source_basenames = project.files.map { |file| File.basename(file.path.to_s) }
generated_swift_names = template_names + ['BloomNativeActivityAttributes.swift']
conflicts = generated_swift_names & source_basenames
fail_setup("Project already references generated filenames: #{conflicts.join(', ')}") unless conflicts.empty?

host_entitlement_values = host.build_configurations.map { |config| config.build_settings['CODE_SIGN_ENTITLEMENTS'] }.compact.reject(&:empty?).uniq
fail_setup('Host configurations use different CODE_SIGN_ENTITLEMENTS paths; merge the App Group into each first.') if host_entitlement_values.length > 1
entitlements_relative = host_entitlement_values.first || 'Runner/BloomNativeExperiences.entitlements'
fail_setup("Unsupported build-variable path in CODE_SIGN_ENTITLEMENTS: #{entitlements_relative}") if entitlements_relative.include?('$(')
entitlements_path = File.expand_path(entitlements_relative, project_root)
project_root_path = Pathname.new(project_root)
fail_setup('CODE_SIGN_ENTITLEMENTS must resolve inside the Xcode project directory.') unless Pathname.new(entitlements_path).relative_path_from(project_root_path).to_s !~ /\A\.\.(?:\/|\z)/
fail_setup("CODE_SIGN_ENTITLEMENTS path is not a regular file: #{entitlements_path}") if File.exist?(entitlements_path) && !File.file?(entitlements_path)
fail_setup("Cannot write host entitlements in #{File.dirname(entitlements_path)}") unless File.writable?(File.dirname(entitlements_path))
entitlements_existed = File.file?(entitlements_path)
entitlements_original = File.binread(entitlements_path) if entitlements_existed
existing_entitlements = if entitlements_existed
  parsed = Xcodeproj::Plist.read_from_path(entitlements_path)
  fail_setup("Entitlements file must contain a dictionary: #{entitlements_path}") unless parsed.is_a?(Hash)
  parsed
else
  {}
end
groups = Array(existing_entitlements['com.apple.security.application-groups'])
merged_entitlements = existing_entitlements.merge('com.apple.security.application-groups' => (groups + [options[:app_group]]).uniq)

# INFOPLIST_KEY_* settings are ignored by many Flutter hosts with an explicit
# Info.plist. Merge the actual input plists as well, with rollback on failure.
host_plists = {}
host.build_configurations.each do |config|
  relative = config.build_settings['INFOPLIST_FILE']
  next if relative.nil? || relative.empty?
  relative = relative.gsub('$(SRCROOT)', project_root).gsub('${SRCROOT}', project_root)
  fail_setup("Unresolved INFOPLIST_FILE: #{relative}") if relative.include?('$(') || relative.include?('${')
  path = File.expand_path(relative, project_root)
  fail_setup('INFOPLIST_FILE must resolve inside the project directory.') if Pathname.new(path).relative_path_from(project_root_path).to_s.match?(/\A\.\.(?:\/|\z)/)
  fail_setup("Info.plist missing or not writable: #{path}") unless File.file?(path) && File.writable?(path)
  original = File.binread(path)
  dictionary = Xcodeproj::Plist.read_from_path(path)
  fail_setup("Info.plist must contain a dictionary: #{path}") unless dictionary.is_a?(Hash)
  host_plists[path] = [original, dictionary.merge('NSSupportsLiveActivities' => true)]
end

templates = template_names.to_h { |name| [name, File.read(File.join(template_root, name))] }
widget_kind = "#{options[:bundle_id]}.snapshot"
control_kind = "#{options[:bundle_id]}.feature-control"
control_key = "#{options[:bundle_id]}.control.enabled"
templates.transform_values! do |source|
  source.gsub('group.com.example.bloom', options[:app_group])
    .gsub('com.example.bloom.snapshot', widget_kind)
    .gsub('com.example.bloom.feature-control', control_kind)
    .gsub('com.example.bloom.control.enabled', control_key)
end

flutter_config = File.join(project_root, 'Flutter', 'Generated.xcconfig')
flutter_values = File.file?(flutter_config) ? File.readlines(flutter_config).filter_map { |line|
  key, value = line.strip.split('=', 2)
  [key, value] if value
}.to_h : {}
version = flutter_values['FLUTTER_BUILD_NAME'] || host.build_configurations.first.build_settings['MARKETING_VERSION'] || '1.0.0'
build_number = flutter_values['FLUTTER_BUILD_NUMBER'] || host.build_configurations.first.build_settings['CURRENT_PROJECT_VERSION'] || '1'
fail_setup('Resolve the host app version/build variables before generating the extension.') if [version, build_number].any? { |value| value.include?('$(') }

widget_info = {
  'CFBundleDisplayName' => 'Bloom Widgets',
  'CFBundleExecutable' => '$(EXECUTABLE_NAME)',
  'CFBundleName' => '$(PRODUCT_NAME)',
  'CFBundleDevelopmentRegion' => '$(DEVELOPMENT_LANGUAGE)',
  'CFBundleInfoDictionaryVersion' => '6.0',
  'CFBundleIdentifier' => '$(PRODUCT_BUNDLE_IDENTIFIER)',
  'CFBundlePackageType' => 'XPC!',
  'CFBundleShortVersionString' => version,
  'CFBundleVersion' => build_number,
  'NSExtension' => {
    'NSExtensionPointIdentifier' => 'com.apple.widgetkit-extension'
  }
}
widget_entitlements = {
  'com.apple.security.application-groups' => [options[:app_group]]
}

app_source_names = %w[BloomAppShortcuts.swift BloomSnippetIntent.swift BloomWidgetActions.swift]
extension_source_names = %w[BloomNativeWidgets.swift BloomSetValueIntent.swift BloomNativeActivityAttributes.swift BloomWidgetContent.swift BloomWidgetActions.swift]

# All refusal conditions are checked before project or host files are changed.
widget_target = project.new_target(:app_extension, extension_name, :ios, '16.1')
widget_target.build_configurations.each do |config|
  settings = config.build_settings
  settings['PRODUCT_BUNDLE_IDENTIFIER'] = options[:bundle_id]
  settings['PRODUCT_NAME'] = extension_name
  settings['INFOPLIST_FILE'] = "#{extension_name}/Info.plist"
  settings['CODE_SIGN_ENTITLEMENTS'] = "#{extension_name}/BloomWidgetExtension.entitlements"
  settings['GENERATE_INFOPLIST_FILE'] = 'NO'
  settings['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
  settings['SKIP_INSTALL'] = 'YES'
  settings['SWIFT_VERSION'] ||= host.build_configurations.first.build_settings['SWIFT_VERSION'] || '5.0'
  settings['TARGETED_DEVICE_FAMILY'] = host.build_configurations.first.build_settings['TARGETED_DEVICE_FAMILY'] || '1,2'
end

group = project.main_group.new_group(extension_name, extension_name)
file_references = {}
generated_names = generated_swift_names + ['PrivacyInfo.xcprivacy', 'Info.plist', 'BloomWidgetExtension.entitlements']
generated_names.each do |name|
  file_references[name] = group.new_file(name)
end
extension_source_names.each { |name| widget_target.source_build_phase.add_file_reference(file_references.fetch(name)) }
widget_target.resources_build_phase.add_file_reference(file_references.fetch('PrivacyInfo.xcprivacy'))
host_source_names = app_source_names
host_source_names.each { |name| host.source_build_phase.add_file_reference(file_references.fetch(name)) }

host.build_configurations.each do |config|
  config.build_settings['CODE_SIGN_ENTITLEMENTS'] = entitlements_relative
  config.build_settings['INFOPLIST_KEY_NSSupportsLiveActivities'] = 'YES'
end

project.root_object.attributes['TargetAttributes'] ||= {}
[host, widget_target].each do |target|
  target_attributes = project.root_object.attributes['TargetAttributes'][target.uuid] ||= {}
  target_attributes['SystemCapabilities'] ||= {}
  target_attributes['SystemCapabilities']['com.apple.ApplicationGroups.iOS'] = { 'enabled' => 1 }
end

host.add_dependency(widget_target)
embed_phase = host.new_copy_files_build_phase('Embed App Extensions')
embed_phase.dst_subfolder_spec = '13'
# Flutter's Thin Binary phase reads the completed app bundle. Embedding after
# that phase creates a cycle through the app Info.plist dependency.
if (thin_phase = host.build_phases.find { |phase| phase.display_name == 'Thin Binary' })
  host.build_phases.delete(embed_phase)
  host.build_phases.insert(host.build_phases.index(thin_phase), embed_phase)
end
embed_build_file = embed_phase.add_file_reference(widget_target.product_reference)
embed_build_file.settings = { 'ATTRIBUTES' => ['CodeSignOnCopy', 'RemoveHeadersOnCopy'] }

generated_files = templates.merge(
  'BloomNativeActivityAttributes.swift' => File.read(activity_source),
  'PrivacyInfo.xcprivacy' => File.read(privacy_source)
)

begin
  FileUtils.mkdir_p(extension_dir)
  generated_files.each { |name, contents| File.write(File.join(extension_dir, name), contents) }
  Xcodeproj::Plist.write_to_path(widget_info, File.join(extension_dir, 'Info.plist'))
  Xcodeproj::Plist.write_to_path(widget_entitlements, File.join(extension_dir, 'BloomWidgetExtension.entitlements'))
  FileUtils.mkdir_p(File.dirname(entitlements_path))
  Xcodeproj::Plist.write_to_path(merged_entitlements, entitlements_path)
  host_plists.each { |path, (_, dictionary)| Xcodeproj::Plist.write_to_path(dictionary, path) }
  project.save
rescue StandardError
  FileUtils.rm_rf(extension_dir) if File.directory?(extension_dir)
  if entitlements_existed
    File.binwrite(entitlements_path, entitlements_original)
  else
    FileUtils.rm_f(entitlements_path)
  end
  host_plists.each { |path, (original, _)| File.binwrite(path, original) }
  File.binwrite(project_file, project_file_original)
  raise
end

puts "Created #{extension_name} target (#{options[:bundle_id]}) in #{project_path}."
puts "App Group: #{options[:app_group]}"
puts "Widget reload kind: #{widget_kind}"
puts 'Review signing and provisioning for the host app and extension in Xcode before running on device.'

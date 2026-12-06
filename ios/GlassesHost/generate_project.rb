# Generates GlassesHost.xcodeproj (a bare host app plus a hosted test bundle for Meta's Mock Device Kit).
# Run: ruby generate_project.rb   (needs the `xcodeproj` gem). The generated project is committed too.
require 'fileutils'
require 'xcodeproj'

FileUtils.rm_rf('GlassesHost.xcodeproj')
proj = Xcodeproj::Project.new('GlassesHost.xcodeproj')
proj.root_object.attributes['LastUpgradeCheck'] = '2600'

app = proj.new_target(:application, 'GlassesHost', :ios, '17.2')
tests = proj.new_target(:unit_test_bundle, 'GlassesHostTests', :ios, '17.2')
tests.add_dependency(app)

group = proj.main_group.new_group('GlassesHost', '.')
app.add_file_references([group.new_file('Sources/GlassesHostApp.swift')])
tests.add_file_references([group.new_file('Tests/GlassesHostTests.swift')])
group.new_file('Info.plist')
group.new_file('GlassesHost.entitlements')

app.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.muslimsalat.glasseshost'
  s['INFOPLIST_FILE'] = 'Info.plist'
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['SWIFT_VERSION'] = '6.0'
  s['TARGETED_DEVICE_FAMILY'] = '1'
  s['CODE_SIGN_STYLE'] = 'Automatic'
  s['CODE_SIGN_ENTITLEMENTS'] = 'GlassesHost.entitlements'
  s['DEVELOPMENT_TEAM'] = ''
  s['SDKROOT'] = 'iphoneos'
  s['SUPPORTED_PLATFORMS'] = 'iphoneos iphonesimulator'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '17.2'
  s['ENABLE_USER_SCRIPT_SANDBOXING'] = 'YES'
end
tests.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.muslimsalat.glasseshosttests'
  s['GENERATE_INFOPLIST_FILE'] = 'YES'
  s['SWIFT_VERSION'] = '6.0'
  s['TEST_HOST'] = '$(BUILT_PRODUCTS_DIR)/GlassesHost.app/GlassesHost'
  s['BUNDLE_LOADER'] = '$(TEST_HOST)'
  s['SDKROOT'] = 'iphoneos'
  s['SUPPORTED_PLATFORMS'] = 'iphoneos iphonesimulator'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '17.2'
end

# Local package (our adapter) and Meta's toolkit
# xcodeproj has no local-package class: write a remote one, then turn it into a local one in the saved file (below).
LOCALS = { 'MuslimSalatGlassesDAT' => 'LOCALPLACEHOLDER_DAT', 'MuslimSalatGlasses' => 'LOCALPLACEHOLDER_CORE' }
locals = LOCALS.map do |name, marker|
  ref = proj.new(Xcodeproj::Project::Object::XCRemoteSwiftPackageReference)
  ref.repositoryURL = marker
  ref.requirement = { 'kind' => 'exactVersion', 'version' => '0' }
  proj.root_object.package_references << ref
  [name, ref]
end.to_h
local = locals['MuslimSalatGlassesDAT']
core = locals['MuslimSalatGlasses']

remote = proj.new(Xcodeproj::Project::Object::XCRemoteSwiftPackageReference)
remote.repositoryURL = 'https://github.com/meta/meta-wearables-dat-ios'
remote.requirement = { 'kind' => 'exactVersion', 'version' => '1.1.0' }
proj.root_object.package_references << remote

def link(proj, target, package, product)
  dep = proj.new(Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
  dep.product_name = product
  dep.package = package
  target.package_product_dependencies << dep
  file = proj.new(Xcodeproj::Project::Object::PBXBuildFile)
  file.product_ref = dep
  target.frameworks_build_phase.files << file
end

link(proj, app, local, 'GlassesDAT')
link(proj, tests, local, 'GlassesDAT')
link(proj, tests, core, 'GlassesCore')
link(proj, tests, remote, 'MWDATCore')
link(proj, tests, remote, 'MWDATDisplay')
link(proj, tests, remote, 'MWDATMockDevice')

# Shared scheme that builds the app and runs the tests
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app)
scheme.add_test_target(tests)
scheme.set_launch_target(app)
scheme.save_as(proj.path, 'GlassesHost', true)

proj.save

pbx = File.join('GlassesHost.xcodeproj', 'project.pbxproj')
text = File.read(pbx)
LOCALS.each do |name, marker|
  text = text.gsub(/isa = XCRemoteSwiftPackageReference;\s*repositoryURL = "?#{marker}"?;\s*requirement = \{[^}]*\};/m,
                   "isa = XCLocalSwiftPackageReference; relativePath = ../#{name};")
  text = text.gsub("XCRemoteSwiftPackageReference \"#{marker}\"", "XCLocalSwiftPackageReference \"#{name}\"")
end
raise 'local package patch did not apply' if text.include?('LOCALPLACEHOLDER')
File.write(pbx, text)
puts 'generated GlassesHost.xcodeproj'

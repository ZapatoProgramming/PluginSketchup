# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'
require_relative 'test_helper'
require 'agent_bridge/support/paths'

class TestPaths < Minitest::Test
  Paths = AgentBridge::Support::Paths

  def setup
    @root = File.realpath(Dir.mktmpdir('paths-root'))
    @outside = File.realpath(Dir.mktmpdir('paths-outside'))
  end

  def teardown
    FileUtils.rm_rf([@root, @outside])
  end

  def test_network_paths
    assert Paths.network?('\\\\servidor\\compartido\\arbol.skp')
    assert Paths.network?('//servidor/compartido/arbol.skp')
    assert Paths.network?('\\/servidor/compartido/arbol.skp')
    assert Paths.network?('\\\\?\\UNC\\servidor\\compartido\\arbol.skp')
    refute Paths.network?('/Users/arq/Descargas/arbol.skp')
    refute Paths.network?('C:\\Users\\arq\\arbol.skp')
  end

  def test_new_file_inside_a_root
    assert Paths.inside?(File.join(@root, 'capturas', 'nueva', 'iso.png'), [@root])
    assert Paths.inside?(@root, [@root])
  end

  def test_paths_outside_every_root
    refute Paths.inside?(File.join(@outside, 'iso.png'), [@root])
    refute Paths.inside?(File.join(@root, '..', File.basename(@outside), 'iso.png'), [@root])
    refute Paths.inside?("#{@root}-otra/iso.png", [@root])
  end

  def test_symbolic_link_out_of_a_root
    File.symlink(@outside, File.join(@root, 'atajo'))

    refute Paths.inside?(File.join(@root, 'atajo', 'iso.png'), [@root])
  end

  def test_dangling_symbolic_links_are_refused
    File.symlink(File.join(@outside, 'no-existe.png'), File.join(@root, 'trampa.png'))
    File.symlink(File.join(@outside, 'no-existe'), File.join(@root, 'carpeta'))

    refute Paths.inside?(File.join(@root, 'trampa.png'), [@root])
    refute Paths.inside?(File.join(@root, 'carpeta', 'iso.png'), [@root])
  end

  def test_any_root_will_do
    assert Paths.inside?(File.join(@outside, 'iso.png'), [nil, @root, @outside])
  end
end

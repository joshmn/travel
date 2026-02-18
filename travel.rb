#!/usr/bin/env ruby

require 'json'
require 'shellwords'

STORE_FILE = File.expand_path('~/.travel.json')

def load_store
  return { 'bookmarks' => {}, 'aliases' => {} } unless File.exist?(STORE_FILE)
  data = JSON.parse(File.read(STORE_FILE))
  { 'bookmarks' => data['bookmarks'] || {}, 'aliases' => data['aliases'] || {} }
rescue JSON::ParseError
  { 'bookmarks' => {}, 'aliases' => {} }
end

def save_store(store)
  File.write(STORE_FILE, JSON.pretty_generate(store))
end

def fuzzy_match(bookmarks, query)
  q = query.downcase
  exact = bookmarks.select { |k, _| k.downcase == q }.to_a
  return exact if exact.any?

  bookmarks
    .select { |k, _| k.downcase.include?(q) }
    .sort_by { |k, _| [k.downcase.start_with?(q) ? 0 : 1, k.length] }
    .to_a
end

def pick_from_list(matches)
  matches.each_with_index do |(name, path), i|
    $stderr.printf "  %d. %-20s %s\n", i + 1, name, path
  end
  $stderr.print "pick (1-#{matches.length}): "

  input = $stdin.gets&.strip
  return nil if input.nil? || input.empty?

  if input =~ /^\d+$/
    idx = input.to_i - 1
    matches[idx] if idx >= 0 && idx < matches.length
  else
    matches.find { |name, _| name.downcase == input.downcase }
  end
end

store     = load_store
bookmarks = store['bookmarks']
aliases   = store['aliases']
args      = ARGV.dup
command   = args.shift

case command
when 'add', 'a'
  name = args[0]
  path = args[1] ? File.expand_path(args[1]) : Dir.pwd

  unless name
    $stderr.puts "usage: t add <name> [path]"
    exit 1
  end

  unless Dir.exist?(path)
    $stderr.puts "not a directory: #{path}"
    exit 1
  end

  existed = bookmarks.key?(name)
  bookmarks[name] = path
  save_store(store)
  $stderr.puts existed ? "updated #{name} -> #{path}" : "added #{name} -> #{path}"

when 'rm', 'remove'
  name = args[0]
  unless name
    $stderr.puts "usage: t rm <name>"
    exit 1
  end

  if bookmarks.delete(name)
    save_store(store)
    $stderr.puts "removed #{name}"
  else
    $stderr.puts "no bookmark: #{name}"
    exit 1
  end

when 'ls', 'list'
  if bookmarks.empty?
    $stderr.puts "no bookmarks yet"
  else
    max = bookmarks.keys.map(&:length).max
    bookmarks.sort.each { |name, path| $stderr.printf "%-#{max}s  %s\n", name, path }
  end

when 'action'
  subcommand = args.shift

  case subcommand
  when 'add', 'a'
    shortcut, cmd = args[0], args[1]
    unless shortcut && cmd
      $stderr.puts "usage: t action add <shortcut> <command>"
      exit 1
    end
    aliases[shortcut] = cmd
    save_store(store)
    $stderr.puts "added action #{shortcut} -> #{cmd}"

  when 'rm', 'remove'
    shortcut = args[0]
    unless shortcut
      $stderr.puts "usage: t action rm <shortcut>"
      exit 1
    end
    if ALIASES.key?(shortcut)
      $stderr.puts "#{shortcut} is a built-in alias and cannot be removed"
      exit 1
    end
    if aliases.delete(shortcut)
      save_store(store)
      $stderr.puts "removed action #{shortcut}"
    else
      $stderr.puts "no action: #{shortcut}"
      exit 1
    end

  when 'ls', 'list', nil
    max = aliases.keys.map(&:length).max
    aliases.sort.each do |shortcut, cmd|
      builtin = ALIASES.key?(shortcut) ? " (built-in)" : ""
      $stderr.printf "%-#{max}s  %s%s\n", shortcut, cmd, builtin
    end

  else
    $stderr.puts "unknown action subcommand: #{subcommand}"
    exit 1
  end

when 'install'
  script  = File.expand_path($0)
  fn      = args[0] || 't'
  shell   = ENV['SHELL'] || 'sh'
  rc = case shell
  when /zsh/  then '~/.zshrc'
  when /bash/ then '~/.bashrc'
  else '~/.profile'
  end

  $stderr.puts "add this to your #{rc}:\n\n"
  puts <<~SHELL
    #{fn}() {
      eval "\$(ruby #{script} "\$@")"
    }
  SHELL

  if shell =~ /zsh/
    puts <<~SHELL

      _#{fn}() {
        local completions
        completions=(\$(ruby #{script} --complete "\${words[2]}"))
        compadd \$completions
      }
      compdef _#{fn} #{fn}
    SHELL
  end

when '--complete'
  prefix = args[0] || ''
  bookmarks.keys.select { |k| k.start_with?(prefix) }.sort.each { |k| puts k }

when nil, '--help', '-h'
  $stderr.puts "usage:"
  $stderr.puts "  t <query>                    travel to a bookmark (fuzzy match)"
  $stderr.puts "  t add <name> [path]          add bookmark (defaults to current dir)"
  $stderr.puts "  t rm <name>                  remove bookmark"
  $stderr.puts "  t ls                         list all bookmarks"
  $stderr.puts "  t action add <shortcut> <cmd>  add an action alias"
  $stderr.puts "  t action rm <shortcut>         remove an action alias"
  $stderr.puts "  t action ls                    list all action aliases"
  exit command ? 0 : 1

else
  inline_action = args[0]&.downcase
  query, subpath = command.split('/', 2)
  matches = fuzzy_match(bookmarks, query)

  if matches.empty?
    $stderr.puts "no match for '#{query}'"
    exit 1
  end

  chosen = if matches.length == 1
    matches.first
  else
    $stderr.puts "matches:"
    pick_from_list(matches)
  end

  unless chosen
    $stderr.puts "cancelled"
    exit 1
  end

  name, path = chosen
  path = File.join(path, subpath) if subpath

  unless Dir.exist?(path)
    $stderr.puts "path no longer exists: #{path}"
    $stderr.puts "remove it with: t rm #{name}"
    exit 1
  end

  action = if inline_action
    aliases.fetch(inline_action, inline_action)
  else
    $stderr.print "action [cd]: "
    input = $stdin.gets&.strip&.downcase
    input.nil? || input.empty? ? 'cd' : aliases.fetch(input, input)
  end

  puts "#{action} #{Shellwords.escape(path)}"
end

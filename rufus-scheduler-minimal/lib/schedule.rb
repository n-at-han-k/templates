run "every 30 minutes", name: "cleanup:expired_items" do
  task = Rake::Task['cleanup:expired_items']
  task.reenable
  task.invoke
end

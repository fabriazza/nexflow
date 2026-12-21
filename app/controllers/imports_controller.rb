class ImportsController < ApplicationController
  before_action :authenticate_user!

  def new
  end

  def create
    file = params[:file]
    if file.blank?
      redirect_to new_import_path, alert: t("imports.no_file")
      return
    end

    format = params[:import_format].presence || infer_format(file)
    contents = file.respond_to?(:read) ? file.read : file.to_s
    importer = format == "json" ? Ingestion::JsonImporter.new(contents) : Ingestion::CsvImporter.new(contents)
    parsed = importer.call

    entries = parsed.entries.map { |entry| stringify_entry(entry) }
    @preview = Ingestion::ReadingUpserter.new(user: current_user, source_name: format).call(entries, dry_run: true)
    @entries = entries
    @parse_errors = parsed.errors
    @format = format
    @token = Imports::Store.save(user: current_user, entries: entries, parse_errors: parsed.errors, format: format)

    render :preview
  end

  def confirm
    payload = Imports::Store.load(token: params[:token], user: current_user)
    if payload.nil?
      redirect_to new_import_path, alert: t("imports.no_file")
      return
    end

    result = Ingestion::ReadingUpserter.new(user: current_user, source_name: payload["format"]).call(payload["entries"])
    Imports::Store.delete(params[:token])

    summary = "#{t('imports.accepted')}: #{result.accepted} · #{t('imports.duplicates')}: #{result.duplicates} · #{t('imports.errors')}: #{result.errors.size}"
    redirect_to consumptions_path, notice: summary
  end

  private

  def infer_format(file)
    extension = file.respond_to?(:original_filename) ? File.extname(file.original_filename.to_s) : ""
    extension.downcase == ".json" ? "json" : "csv"
  end

  def stringify_entry(entry)
    {
      "meter" => entry[:meter] || entry["meter"],
      "at" => entry[:at] || entry["at"],
      "value" => entry[:value] || entry["value"],
      "row" => entry[:row] || entry["row"],
      "raw" => entry[:raw] || entry["raw"]
    }
  end
end

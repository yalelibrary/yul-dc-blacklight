# frozen_string_literal: true

# Annotations controller used for full text annotation requests
class AnnotationsController < ApplicationController
  include Blacklight::Catalog
  include BlacklightHelper
  include CheckAuthorization
  before_action :check_authorization, only: [:full_text]

  FULLTEXT_FIELDS = ['child_fulltext_wstsim', 'parent_ssi', 'child_fulltext_updated_dtsi', 'child_fulltext_note_ssi'].freeze

  def full_text
    @oid = params[:oid]
    @child_oid = params[:child_oid]
    @response, @child_document = search_service.fetch(@child_oid, { fl: FULLTEXT_FIELDS })
    child_doc = @child_document.response['response']['docs'].first
    if child_doc["parent_ssi"] == @oid
      render json: fulltext_response(child_doc)
    else
      render json: { error: 'unauthorized' }.to_json, status: :unauthorized
    end
  end

  def search_for_item
    # called by CheckAuthorization.  Load parent visibility:
    search_service.fetch(params[:oid], { fl: ['visibility_ssi'] })
  end

  private

  def manifest_base_url
    @manifest_base_url ||= (ENV["IIIF_MANIFESTS_BASE_URL"] || "http://localhost:3000/manifests")
  end

  def fulltext_response(child_doc)
    {
      "id": request.original_url,
      "type": "Annotation",
      "motivation": "supplementing",
      "body": {
        "type": "TextualBody",
        "value": child_doc["child_fulltext_wstsim"]&.join('\n')
      },
      "target": File.join(manifest_base_url.to_s, "oid/#{@oid}/canvas/#{@child_oid}"),
      "textLastUpdated": format_text_last_updated(child_doc["child_fulltext_updated_dtsi"]),
      "textNote": child_doc["child_fulltext_note_ssi"]
    }.compact
  end

  # Matches the format shown in management, e.g. "2026-10-15 12:01:01 UTC"
  def format_text_last_updated(timestamp)
    return if timestamp.blank?
    Time.zone.parse(timestamp).utc.strftime('%Y-%m-%d %H:%M:%S UTC')
  end
end

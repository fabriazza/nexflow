module ApplicationHelper
  def nav_link(label, path, match: nil)
    active = match ? request.path.start_with?(match) : request.path == path
    classes = if active
      "border-b border-blue pb-0.5 text-text no-underline"
    else
      "border-b border-transparent pb-0.5 text-sub no-underline hover:text-text"
    end
    link_to label, path, class: "text-[13px] #{classes}"
  end

  def active_locale?(locale)
    I18n.locale.to_s == locale.to_s
  end

  def locale_label(locale)
    locale.to_s == "it" ? "IT" : "EN"
  end

  def utility_accent(utility_type)
    case utility_type&.slug
    when "electricity" then "text-amber"
    when "gas" then "text-blue"
    when "water" then "text-ok"
    else "text-sub"
    end
  end
end
